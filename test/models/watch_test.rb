require "test_helper"

class WatchTest < ActiveSupport::TestCase
  setup do
    Listing.list!("coinbase", [ { symbol: "BTC-USD", base: "BTC", quote: "USD", name: "Bitcoin" },
                                { symbol: "ETH-USD", base: "ETH", quote: "USD", name: "Ethereum" } ])
    Listing.list!("kraken", [ { symbol: "BTC/USD", base: "BTC", quote: "USD", name: nil },
                              { symbol: "BTC/EUR", base: "BTC", quote: "EUR", name: nil } ])
  end

  test "each exchange is to hear every listing of a watched pair, and nothing else" do
    Watch.start!("btc", "usd")

    assert_equal({ "coinbase" => %w[BTC-USD], "kraken" => %w[BTC/USD], "cryptocom" => [], "gate" => [],
                   "kalshi" => [], "polymarket" => [] },
                 Watch.symbols_by_exchange)
  end

  test "watching a pair twice is one watch; stopping removes it" do
    2.times { Watch.start!("ETH", "USD") }

    assert_equal 1, Watch.count
    Watch.stop!("eth", "usd")

    assert_equal({ "coinbase" => [], "kraken" => [], "cryptocom" => [], "gate" => [],
                   "kalshi" => [], "polymarket" => [] },
                 Watch.symbols_by_exchange)
  end

  test "the watched pairs are in the order they were added" do
    Watch.start!("ETH", "USD")
    Watch.start!("BTC", "USD")

    assert_equal %w[ETH-USD BTC-USD], Pair.watched.map(&:symbol)
  end
end
