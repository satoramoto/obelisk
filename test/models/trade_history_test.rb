require "test_helper"

# Reading a market's trades back to its first (TradeHistory, docs/history.md), answered from made-up
# REST responses: nothing reaches the network, and no time passes.
class TradeHistoryTest < ActiveSupport::TestCase
  FIRST = Time.utc(2026, 1, 1)
  TRADES = 2_500

  def coinbase
    tape = (1..TRADES).map { |id| trade(id) }
    ->(url) { JSON.generate(page(tape, Rack::Utils.parse_query(URI(url).query))) }
  end

  def page(tape, query)
    older = query["after"] ? tape.select { |trade| trade[:trade_id] < query["after"].to_i } : tape
    older.last(query["limit"].to_i).reverse
  end

  def trade(id)
    { trade_id: id, side: id.even? ? "buy" : "sell", size: "0.01", price: (100 + id).to_s,
      time: (FIRST + id).iso8601(6) }
  end

  def history = TradeHistory.for!([ %w[coinbase BTC-USD] ]).sole

  def read(history, get: coinbase, **)
    TradeHistory.read!([ history ], get: get, pause: ->(_seconds) {}, refresh: false, **)
    history.reload
  end

  test "names the markets to read, in order, from config/history.yml" do
    assert_equal [ %w[coinbase PEARL-USD], %w[coinbase BTC-USD] ], TradeHistory.configured
  end

  test "reads a market back to its first trade, builds candles, and says none is missing" do
    history = read(history())

    assert_predicate history, :complete?
    assert_predicate history, :source_exhausted?
    assert_equal [ TRADES, 1, FIRST + 1, FIRST + TRADES ],
                 [ history.newest_trade_id, history.oldest_trade_id, history.oldest_traded_at,
                   history.newest_traded_at ]
    assert_equal [ 3, TRADES, TRADES ], [ history.pages, history.trades_read, history.trades_saved ]
    assert_operator history.candles_added, :>, 0
    assert_equal history.candles_added, Candle.where(market: history.market, interval: 60).count
    assert_equal TRADES, Trade.where(market: history.market).count
    assert_equal [ "1", "sell", 101.0, FIRST + 1 ],
                 Trade.find_by(trade_id: "1").attributes.values_at("trade_id", "side", "price", "traded_at")
    assert_equal 0, history.missing
  end

  test "stops between pages when told to, and starts again from the cursor reached" do
    pages = 0
    history = read(history(), running: -> { (pages += 1) <= 1 })

    assert_not_predicate history, :complete?
    assert_equal [ 1, 1501, "1501" ], [ history.pages, history.oldest_trade_id, history.cursor ]

    history = read(TradeHistory.for!([ %w[coinbase BTC-USD] ]).sole)

    assert_predicate history, :complete?
    assert_equal [ 3, TRADES ], [ history.pages, Trade.count ]
  end

  test "a trade the feeds already saved is read but not saved again" do
    market = Market.create!(exchange: "coinbase", symbol: "BTC-USD", base: "BTC", quote: "USD")
    Trade.record!([ Print.new(key: market.key, at: FIRST + 2_000, price: 2_100.0, size: 0.01, side: "buy",
                              trade_id: "2000") ], ids: { market.key => market.id })

    history = read(history())

    assert_equal [ TRADES, TRADES - 1 ], [ history.trades_read, history.trades_saved ]
    assert_equal TRADES, Trade.count
  end

  test "a page that fails is counted, kept as the last error, waited out, and asked for again" do
    calls = 0
    flaky = coinbase
    get = ->(url) { (calls += 1) == 2 ? raise(Catalog::Error, "api.exchange.coinbase.com answered 429") : flaky.call(url) }
    waits = []

    history = stub_const(History, :TRIES, 1) do
      TradeHistory.read!([ history() ], get: get, pause: ->(seconds) { waits << seconds }, refresh: false)
      TradeHistory.sole
    end

    assert_predicate history, :complete?
    assert_equal [ 4, TRADES ], [ history.pages, Trade.count ]
    assert_equal "Catalog::Error: api.exchange.coinbase.com answered 429", history.last_error
    assert_includes waits, TradeHistory::RETRY
    assert_equal 0, history.missing
  end

  test "an id with no trade saved is counted missing" do
    history = read(history())
    Trade.where(trade_id: %w[7 8]).delete_all

    assert_equal 2, history.missing
  end

  test "an exchange with no trades_page reader is refused" do
    history = history()
    unsupported = Struct.new(:name).new("custom")
    history.define_singleton_method(:exchange) { unsupported }

    assert_raises(ArgumentError) { read(history) }
  end

  test "a line saying how far it has read" do
    history = read(history())

    assert_equal "coinbase BTC-USD (backward): complete (exhausted), back to 2026-01-01T00:00:01Z (id 1), " \
                 "2500 saved of 2500 read (#{history.candles_added} candles) in 3 requests", history.to_s
  end
end
