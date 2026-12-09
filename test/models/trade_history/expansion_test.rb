require "test_helper"

# Watchlist-driven TradeHistory, scopes, gap filling, non-numeric trade IDs, and MarketHistoryType.
class TradeHistory::ExpansionTest < ActiveSupport::TestCase
  FIRST = Time.utc(2026, 1, 1)

  test "for_watched! creates histories for every watched listing with each exchange's direction" do
    Watch.start!("BTC", "USD")
    Listing.list!("coinbase", [ { symbol: "BTC-USD", base: "BTC", quote: "USD" } ])
    Listing.list!("kraken", [ { symbol: "BTC/USD", base: "BTC", quote: "USD" } ])

    histories = TradeHistory.for_watched!
    actual = histories.map { |item| [ item.market.exchange, item.market.symbol, item.direction ] }

    assert_equal [ %w[coinbase BTC-USD backward], %w[kraken BTC/USD forward] ], actual
  end

  test "scopes filter incomplete, complete, and ordered histories" do
    first, second = TradeHistory.for!([ %w[coinbase BTC-USD], %w[kraken BTC/USD] ])
    first.update!(completed_at: FIRST)

    assert_equal [ first ], TradeHistory.complete.to_a
    assert_equal [ second ], TradeHistory.incomplete.to_a
    assert_equal [ first, second ], TradeHistory.ordered.to_a
  end

  test "supports duck-typed venues with non-numeric trade ids (UUIDs/hashes)" do
    history = TradeHistory.for!([ %w[coinbase BTC-USD] ]).sole
    prints = [
      Print.new(key: history.market.key, at: FIRST + 10, price: 0.55, size: 10.0, side: "buy",
                trade_id: "550e8400-e29b-41d4-a716-446655440000"),
      Print.new(key: history.market.key, at: FIRST + 130, price: 0.60, size: 5.0, side: "sell",
                trade_id: "0xdeadbeef")
    ]
    venue = Struct.new(:pages) do
      def trades_page(_symbol, get:, cursor: nil, direction: "backward")
        raise unless get && direction == "backward"

        { prints: cursor ? [] : pages, next_cursor: "tok_next", exhausted: true }
      end
    end.new(prints)

    history.read_page!(venue, get: ->(_) {}, now: FIRST + 300, build_candles: false)
    history.reload

    assert_predicate history, :complete?
    assert_predicate history, :source_exhausted?
    assert_nil history.oldest_trade_id
    assert_nil history.newest_trade_id
    assert_nil history.missing
    assert_equal "tok_next", history.cursor
    assert_equal [ FIRST + 10, FIRST + 130, 0 ],
                 [ history.oldest_traded_at, history.newest_traded_at, history.candles_added ]
  end

  test "fill_gap! fills trades newer than newest_traded_at and advances newest_traded_at" do
    history = TradeHistory.for!([ %w[coinbase BTC-USD] ]).sole
    history.update!(oldest_trade_id: 1, newest_trade_id: 100, oldest_traded_at: FIRST + 1,
                    newest_traded_at: FIRST + 100)
    gap_start = history.newest_traded_at
    gap_trades = (1..120).map do |offset|
      { trade_id: (100 + offset).to_s, product_id: "BTC-USD", price: (2700 + offset).to_s, size: "0.5",
        side: "BUY", time: (gap_start + offset).iso8601(3) }
    end
    get = lambda do |url|
      query = Rack::Utils.parse_query(URI(url).query)
      slice = gap_trades.select { |item| Time.iso8601(item[:time]).to_i < query["end"].to_i }
      JSON.generate(trades: slice.last(query["limit"].to_i).reverse)
    end

    saved = history.fill_gap!(history.exchange, get: get, now: gap_start + 180)
    history.reload

    assert_equal 120, saved
    assert_equal 220, history.newest_trade_id
    assert_equal gap_start + 120, history.newest_traded_at
    assert_equal 120, Trade.where(market: history.market).count
  end

  test "MarketHistoryType exposes all history fields with descriptions" do
    type = Graph::Types::MarketHistoryType
    expected = %w[exchange symbol direction complete sourceExhausted oldestTradedAt newestTradedAt completedAt
                  pages tradesRead tradesSaved candlesAdded lastError lastErrorAt]

    assert_equal expected.sort, type.fields.keys.sort
    type.fields.each_value { |field| assert_predicate field.description, :present? }
  end
end
