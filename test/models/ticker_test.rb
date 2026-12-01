require "test_helper"

class TickerTest < ActiveSupport::TestCase
  test "the mid and the spread in basis points" do
    ticker = Ticker.new(bid: 99.0, ask: 101.0, last: 100.5)

    assert_in_delta 100.0, ticker.mid
    assert_in_delta 200.0, ticker.spread_bps
  end

  test "with a side missing the mid is the last price and there is no spread" do
    ticker = Ticker.new(bid: 99.0, last: 100.5)

    assert_in_delta 100.5, ticker.mid
    assert_nil ticker.spread_bps
  end

  test "record! leaves out a tick for a market we do not watch" do
    ids = watch([ Exchange::Kraken.new(%w[BTC/USD]) ])
    Ticker.record!(
      [ Tick.new(key: %w[kraken BTC/USD], at: Time.current, bid: 1.0),
        Tick.new(key: %w[kraken DOGE/USD], at: Time.current, bid: 2.0) ], ids: ids
    )

    assert_equal [ 1.0 ], Ticker.pluck(:bid)
  end
end
