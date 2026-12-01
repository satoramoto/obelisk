require "test_helper"

class PairCandlesTest < ActiveSupport::TestCase
  setup do
    @ids = watch([ Exchange::Coinbase.new(%w[BTC-USD]), Exchange::Kraken.new(%w[BTC/USD]) ])
    @start = Time.utc(2026, 12, 1, 12, 0)
  end

  def bar(key, minute, figures)
    open, high, low, close, volume = figures
    { market_id: @ids.fetch(key), interval: 60, opened_at: @start + minute.minutes, open: open, high: high, low: low,
      close: close, volume: volume, trades: 1 }
  end

  def candles(interval)
    PairCandles.new([ Pair.new("BTC", "USD") ], from: @start, to: @start + 1.hour, interval:)["BTC-USD"]
  end

  def figures(candles) = candles.map { |c| [ c.time, c.open, c.high, c.low, c.close, c.volume ] }

  test "a pair's minute is its exchanges' mean open and close, highest high, lowest low and summed volume" do
    Candle.create!([ bar(%w[coinbase BTC-USD], 0, [ 100.0, 104.0, 99.0, 102.0, 1.0 ]),
                     bar(%w[kraken BTC/USD], 0, [ 102.0, 103.0, 98.0, 104.0, 2.0 ]) ])

    assert_equal [ [ @start, 101.0, 104.0, 98.0, 103.0, 3.0 ] ], figures(candles(60))
  end

  test "a longer candle is its minutes' first open, extremes, last close and summed volume" do
    Candle.create!([ bar(%w[coinbase BTC-USD], 0, [ 100.0, 101.0, 99.0, 100.5, 1.0 ]),
                     bar(%w[coinbase BTC-USD], 3, [ 100.5, 106.0, 100.0, 105.0, 2.0 ]),
                     bar(%w[coinbase BTC-USD], 5, [ 105.0, 105.0, 104.0, 104.5, 1.0 ]) ])

    assert_equal [ [ @start, 100.0, 106.0, 99.0, 105.0, 3.0 ],
                   [ @start + 5.minutes, 105.0, 105.0, 104.0, 104.5, 1.0 ] ],
                 figures(candles(300))
  end
end
