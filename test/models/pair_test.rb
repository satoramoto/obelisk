require "test_helper"

class PairTest < ActiveSupport::TestCase
  setup do
    @ids = watch([ Exchange::Coinbase.new(%w[BTC-USD]), Exchange::Kraken.new(%w[BTC/USD ETH/USD]) ])
    at = Time.current
    Ticker.record!([
                     Tick.new(key: %w[coinbase BTC-USD], at: at, bid: 100.0, ask: 102.0),
                     Tick.new(key: %w[kraken BTC/USD], at: at, bid: 101.0, ask: 103.0),
                     Tick.new(key: %w[kraken ETH/USD], at: at, bid: 5.0, ask: 6.0)
                   ], ids: @ids)
    books = {
      %w[coinbase BTC-USD] => [ [ [ 100.0, 1.0 ], [ 99.0, 2.0 ] ], [ [ 102.0, 1.0 ] ] ],
      %w[kraken BTC/USD] => [ [ [ 101.0, 0.5 ], [ 100.0, 0.25 ] ], [ [ 102.0, 3.0 ], [ 103.0, 1.0 ] ] ]
    }.map do |key, (bids, asks)|
      [ key,
        OrderBook.new.apply(BookChange.new(key: key, at: at, snapshot: true, bids: bids,
                                           asks: asks)) ]
    end
    BookSnapshot.record!(books, ids: @ids)
    @pair = Pair.new("btc", "usd")
  end

  test "the best bid and ask across exchanges, and whose" do
    assert_equal [ 101.0, "kraken" ], @pair.best_bid
    assert_equal [ 102.0, "coinbase" ], @pair.best_ask
  end

  test "merges the books level by level with each exchange's part" do
    book = @pair.book(levels: 2)

    assert_equal [ Pair::Level.new(price: 101.0, size: 0.5, venues: { "kraken" => 0.5 }),
                   Pair::Level.new(price: 100.0, size: 1.25,
                                   venues: { "coinbase" => 1.0, "kraken" => 0.25 }) ], book[:bids]
    assert_equal [ 102.0, 4.0 ], [ book[:asks].first.price, book[:asks].first.size ]
  end
end
