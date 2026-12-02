require "test_helper"

class Feed::StreamTest < ActiveSupport::TestCase
  setup do
    @tape = Tape.new
    @now = Time.utc(2026, 12, 1, 18, 30, 40)
    @clock = FakeClock.new(@now)
  end

  def stream(exchange, sockets)
    Feed::Stream.new(exchange, tape: @tape, connect: ->(_url) { sockets.shift }, clock: @clock)
  end

  test "subscribes, reads each message into the tape, and connects again when the server closes" do
    first = FakeSocket.new([ saved_text("kraken/ticker"), saved_text("kraken/heartbeat") ])
    second = FakeSocket.new([])
    stream(Exchange::Kraken.new(%w[BTC/USD], clock: -> { @now }), [ first, second ]).run(sessions: 2)

    assert_equal(%w[ticker book trade], first.written.map { |sent| sent.dig("params", "channel") })
    assert_in_delta 96_501.1, @tape.tick(%w[kraken BTC/USD]).bid, 0
    assert_predicate first, :closed?
    news = @tape.drain(@now).feeds.fetch("kraken")
    assert_equal [ 2, 2 ], [ news.messages, news.reconnects ]
  end

  test "answers Crypto.com's heartbeat and waits its second before subscribing" do
    socket = FakeSocket.new([ saved_text("cryptocom/heartbeat") ])
    stream(Exchange::CryptoCom.new(%w[BTC_USD]), [ socket ]).run(sessions: 1)

    assert_equal([ "subscribe", "public/respond-heartbeat" ], socket.written.map { |sent| sent["method"] })
    assert_equal 1_796_149_840_000, socket.written.last["id"]
    assert_equal [ 1, 1 ], @clock.rests
  end

  test "backs off longer after each failure in a row, and starts over once a message is heard" do
    refused = ->(_url) { raise Errno::ECONNREFUSED }
    Feed::Stream.new(Exchange::Coinbase.new(%w[BTC-USD]), tape: @tape, connect: refused, clock: @clock).run(sessions: 8)

    assert_equal [ 1, 2, 4, 8, 15, 30, 30, 30 ], @clock.rests
  end

  test "a gap ends the connection, and the next starts from a fresh snapshot" do
    gapped = FakeSocket.new([ saved_text("coinbase/ticker"), saved_text("coinbase/l2_update") ])
    fresh = FakeSocket.new([ saved_text("coinbase/ticker") ])
    stream(Exchange::Coinbase.new(%w[BTC-USD]), [ gapped, fresh ]).run(sessions: 2)

    news = @tape.drain(@now).feeds.fetch("coinbase")
    assert_equal 1, news.gaps
    assert_predicate gapped, :closed?
    assert_equal 2, news.messages
  end

  test "a connection that hears nothing is given up on" do
    silent = Object.new
    def silent.write_text(_) = nil
    def silent.read = sleep(1)
    def silent.close = nil
    stub_const(Feed::Stream, :STALE, 0.05) do
      stream(Exchange::Kraken.new(%w[BTC/USD]), [ silent ]).run(sessions: 1)
    end

    assert_match "no message in", @tape.drain(@now).feeds.fetch("kraken").last_error
  end

  test "a watch added or removed is subscribed or unsubscribed on the open connection, without reconnecting" do
    socket = FakeSocket.new([])
    kraken = stream(Exchange::Kraken.new(%w[BTC/USD ETH/USD], clock: -> { @now }), [])
    kraken.instance_variable_set(:@socket, socket)
    @tape.record(Tick.new(key: %w[kraken ETH/USD], at: @now, bid: 1.0))
    kraken.retune(%w[BTC/USD SOL/USD])

    assert_equal(%w[unsubscribe unsubscribe unsubscribe subscribe subscribe subscribe], socket.written.pluck("method"))
    assert_equal([ %w[ETH/USD] ] * 3 + [ %w[SOL/USD] ] * 3, socket.written.map { |sent| sent.dig("params", "symbol") })
    assert_equal %w[BTC/USD SOL/USD], kraken.exchange.symbols
    assert_nil @tape.tick(%w[kraken ETH/USD])
    assert_not socket.closed?
  end

  test "a feed with nothing left to hear closes its connection, and that is not a failure" do
    socket = FakeSocket.new([ saved_text("coinbase/heartbeats") ], ending: IOError.new("closed stream"))
    coinbase = stream(Exchange::Coinbase.new(%w[BTC-USD]), [ socket ])
    def socket.read = super.tap { @on_read&.call }
    socket.define_singleton_method(:on_read=) { |hook| @on_read = hook }
    socket.on_read = -> { coinbase.retune([]) }
    coinbase.run(sessions: 1)

    assert_predicate socket, :closed?
    assert_equal 0, @tape.drain(@now).feeds.fetch("coinbase").reconnects
    assert_empty @clock.rests
  end

  test "a feed with no market to hear waits instead of connecting" do
    never = ->(_url) { flunk "connected with nothing to hear" }
    idle = Feed::Stream.new(Exchange::Kraken.new([]), tape: @tape, connect: never, clock: @clock)
    def @clock.rest(seconds) = (rests << seconds).size >= 3 && throw(:enough)
    catch(:enough) { idle.run(sessions: 1) }

    assert_equal [ Feed::Stream::IDLE ] * 3, @clock.rests
  end
end
