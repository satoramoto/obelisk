require "test_helper"

class Feed::PollerTest < ActiveSupport::TestCase
  setup do
    @tape = Tape.new
    @now = Time.utc(2026, 12, 9, 17, 30, 12)
    @clock = FakeClock.new(@now)
    @kalshi = Exchange::Kalshi.new(%w[KXBTC-26DEC31-B100000], api_key_id: nil, private_key: nil, clock: -> { @now })
  end

  def fixture_get
    lambda do |url|
      if url.include?("/orderbook") then saved_text("kalshi/orderbook")
      elsif url.include?("/markets/trades") then saved_text("kalshi/trades")
      else saved_text("kalshi/market")
      end
    end
  end

  test "polls exchange, records events into the tape, and rests poll_interval between polls" do
    poller = Feed::Poller.new(@kalshi, tape: @tape, get: fixture_get, clock: @clock)
    poller.run(polls: 2)

    assert_equal 2, poller.polls
    assert_equal [ 2, 2 ], @clock.rests
    assert_in_delta 0.61, @tape.tick(%w[kalshi KXBTC-26DEC31-B100000]).bid, 0.0001
    assert_equal [ 0.61, 250.0 ], @tape.book(%w[kalshi KXBTC-26DEC31-B100000]).best_bid

    batch = @tape.drain(@now)

    assert_equal 2, batch.feeds.fetch("kalshi").messages
    assert_equal "connected", batch.feeds.fetch("kalshi").state
    assert_equal 2, batch.prints.size
  end

  test "backs off on errors using BACK_OFF and resets after a successful poll" do
    failing = ->(_url) { raise Catalog::Error, "kalshi answered 503" }
    Feed::Poller.new(@kalshi, tape: @tape, get: failing, clock: @clock).run(polls: 8)

    assert_equal [ 1, 2, 4, 8, 15, 30, 30, 30 ], @clock.rests
    news = @tape.drain(@now).feeds.fetch("kalshi")

    assert_equal 8, news.reconnects
    assert_match "503", news.last_error
  end

  test "retune updates watched symbols and forgets removed markets from the tape" do
    poller = Feed::Poller.new(@kalshi, tape: @tape, get: fixture_get, clock: @clock)
    poller.run(polls: 1)
    poller.retune(%w[KXETH-26DEC31-B5000])

    assert_equal %w[KXETH-26DEC31-B5000], @kalshi.symbols
    assert_nil @tape.tick(%w[kalshi KXBTC-26DEC31-B100000])
    assert_nil @tape.book(%w[kalshi KXBTC-26DEC31-B100000])
  end

  test "waits IDLE when no symbols are watched without calling poll" do
    never = ->(_url) { flunk "polled with nothing to hear" }
    empty = Exchange::Kalshi.new([], api_key_id: nil, private_key: nil, clock: -> { @now })
    poller = Feed::Poller.new(empty, tape: @tape, get: never, clock: @clock)
    def @clock.rest(seconds) = (rests << seconds).size >= 3 && throw(:enough)

    catch(:enough) { poller.run(polls: 1) }

    assert_equal [ Feed::Poller::IDLE ] * 3, @clock.rests
  end
end
