require "test_helper"

class TradeTest < ActiveSupport::TestCase
  NOW = Time.utc(2026, 12, 1, 18, 30)

  setup do
    @ids = watch([ Exchange::Coinbase.new(%w[BTC-USD]), Exchange::Kraken.new(%w[BTC/USD]) ])
  end

  def print(key, id, ago, price: 100.0)
    Print.new(key: key, at: NOW - ago, price: price, size: 0.5, side: "buy", trade_id: id)
  end

  test "saves each trade as the exchange sent it, once however often it was sent" do
    Trade.record!([ print(%w[coinbase BTC-USD], "1", 2), print(%w[coinbase BTC-USD], "1", 2),
                    print(%w[kraken BTC/USD], 7, 1, price: 101.0), print(%w[kraken DOGE/USD], "9", 1) ], ids: @ids)

    assert_equal([ [ "kraken", "7", 101.0, NOW - 1 ], [ "coinbase", "1", 100.0, NOW - 2 ] ],
                 Trade.recent(Market.all, 10).map { |t| [ t.market.exchange, t.trade_id, t.price, t.traded_at ] })
  end

  test "keeps only the last fifteen minutes on SQLite; on PostgreSQL Timescale's retention policy drops them" do
    Trade.record!([ print(%w[coinbase BTC-USD], "old", 16.minutes), print(%w[coinbase BTC-USD], "new", 1) ], ids: @ids)
    Trade.prune!(NOW)

    assert_equal Timescale.enabled? ? %w[old new] : %w[new], Trade.order(:traded_at).pluck(:trade_id)
  end

  test "the same trade id at another time is another trade" do
    Trade.record!([ print(%w[coinbase BTC-USD], "1", 2), print(%w[coinbase BTC-USD], "1", 1, price: 101.0) ], ids: @ids)

    assert_equal [ 100.0, 101.0 ], Trade.order(:traded_at).pluck(:price)
  end
end
