require "test_helper"

class TapeTest < ActiveSupport::TestCase
  KEY = %w[coinbase BTC-USD].freeze
  MINUTE = Time.utc(2026, 12, 1, 18, 30)

  setup { @tape = Tape.new }

  def print(at, price, size = 1.0)
    Print.new(key: KEY, at: at, price: price, size: size, side: "buy", trade_id: at.to_f.to_s)
  end

  test "builds a minute's bar from its trades, with the top of book at the time" do
    @tape.record(Tick.new(key: KEY, at: MINUTE, bid: 99.0, ask: 101.0))
    [ [ 5, 100.0 ], [ 20, 104.0 ], [ 40, 98.0 ], [ 59, 101.0 ] ].each do |second, price|
      @tape.record(print(MINUTE + second, price, 0.5))
    end

    bar = @tape.drain(MINUTE + 61).bars.sole
    assert_equal [ MINUTE, 100.0, 104.0, 98.0, 101.0, 2.0, 4, 99.0, 101.0 ],
                 [ bar.opened_at, bar.open, bar.high, bar.low, bar.close, bar.volume, bar.trades, bar.bid_close,
                   bar.ask_close ]
  end

  test "hands on only what changed since the last drain" do
    @tape.record(Tick.new(key: KEY, at: MINUTE, bid: 99.0))
    assert_equal 1, @tape.drain(MINUTE + 1).ticks.size

    assert_predicate @tape.drain(MINUTE + 2), :empty?
  end

  test "a ticker that leaves a figure out keeps the last one" do
    @tape.record(Tick.new(key: KEY, at: MINUTE, bid: 99.0, ask: 101.0, last: 100.0))
    @tape.record(Tick.new(key: KEY, at: MINUTE + 1, bid: 99.5))

    assert_equal Tick.new(key: KEY, at: MINUTE + 1, bid: 99.5, ask: 101.0, last: 100.0), @tape.tick(KEY)
  end

  test "a bar is sealed after its minute and the grace; a trade for it after that is counted late" do
    @tape.record(print(MINUTE + 59, 100.0))
    @tape.drain(MINUTE + 61)
    @tape.record(print(MINUTE + 59.5, 101.0))
    assert_equal 101.0, @tape.drain(MINUTE + 62).bars.sole.close

    @tape.record(print(MINUTE + 59.9, 102.0))
    assert_empty @tape.drain(MINUTE + 63).bars
    assert_equal 1, @tape.late
  end

  test "keeps each market's book at its exchange's depth" do
    tape = Tape.new(depths: { "kraken" => 1 })
    tape.record(BookChange.new(key: %w[kraken BTC/USD], at: MINUTE, snapshot: true,
                               bids: [ [ 1.0, 1.0 ], [ 2.0, 1.0 ] ], asks: []))

    assert_equal [ [ 2.0, 1.0 ] ], tape.book(%w[kraken BTC/USD]).bids
  end

  test "counts what each feed did between drains" do
    @tape.connected("kraken", at: MINUTE)
    2.times { |n| @tape.heard("kraken", [], at: MINUTE + n) }
    @tape.failed("kraken", Exchange::Gap.new("missed one"), at: MINUTE + 3)

    news = @tape.drain(MINUTE + 4).feeds.fetch("kraken")
    assert_equal [ "reconnecting", MINUTE, MINUTE + 1, 2, 1, 1, "Exchange::Gap: missed one" ],
                 [ news.state, news.connected_at, news.last_message_at, news.messages, news.reconnects, news.gaps,
                   news.last_error ]
    assert_empty @tape.drain(MINUTE + 5).feeds
  end
  test "samples every market's latest top of book at each drain, changed or not, but not an exchange that failed" do
    kraken = %w[kraken BTC/USD]
    @tape.record(Tick.new(key: KEY, at: MINUTE, bid: 99.0, ask: 101.0))
    @tape.record(Tick.new(key: kraken, at: MINUTE, bid: 98.0, ask: 100.0))
    assert_equal [ KEY, kraken ], @tape.drain(MINUTE + 1).quotes.map(&:key)

    @tape.failed("kraken", RuntimeError.new("reset"), at: MINUTE + 2)
    batch = @tape.drain(MINUTE + 3)
    assert_equal([ [ KEY, MINUTE + 3 ] ], batch.quotes.map { |tick| [ tick.key, batch.at ] })

    @tape.connected("kraken", at: MINUTE + 4)
    assert_equal [ KEY, kraken ], @tape.drain(MINUTE + 5).quotes.map(&:key)
  end
end
