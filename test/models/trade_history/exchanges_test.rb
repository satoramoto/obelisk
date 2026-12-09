require "test_helper"

# Standardized `trades_page` paging contract across Coinbase, Kraken, Gate and Crypto.com:
# every exchange answers from made-up REST pages, with no network calls and no sleeping.
class TradeHistory::ExchangesTest < ActiveSupport::TestCase
  NOW = Time.utc(2026, 12, 9, 12, 0, 0)

  test "Kraken pages forward by nanosecond `since` and stops when caught up" do
    exchange = Exchange::Kraken.new(%w[BTC/USD])
    t1 = (NOW - 300).to_i
    t2 = (NOW - 120).to_i
    page1 = [
      [ "50000.0", "0.1", t1.to_f, "b", "m", "", 101 ],
      [ "50100.0", "0.2", (t1 + 60).to_f, "s", "l", "", 102 ]
    ]
    page2 = [ [ "50200.0", "0.3", t2.to_f, "b", "m", "", 103 ] ]
    last1 = "#{t1 + 60}000000000"
    last2 = "#{t2}000000000"

    get = lambda do |url|
      query = Rack::Utils.parse_query(URI(url).query)
      assert_equal "XBTUSD", query["pair"]
      if query["since"] == "0"
        JSON.generate(error: [], result: { "XXBTZUSD" => page1, "last" => last1 })
      else
        JSON.generate(error: [], result: { "XXBTZUSD" => page2, "last" => last2 })
      end
    end

    history = TradeHistory.for!([ %w[kraken BTC/USD] ]).sole
    assert_equal "forward", history.direction
    assert_in_delta 2.0, exchange.trades_pause, 0.001

    stub_const(Exchange::Kraken, :HISTORY_PAGE, 2) do
      TradeHistory.read!([ history ], get: get, pause: ->(_) {}, refresh: false)
    end
    history.reload

    assert_predicate history, :complete?
    assert_predicate history, :source_exhausted?
    assert_equal [ 2, 3, 3 ], [ history.pages, history.trades_read, history.trades_saved ]
    assert_equal [ last2, last2 ], [ history.cursor, history.newest_cursor ]
    assert_equal [ Time.at(t1).utc, Time.at(t2).utc ], [ history.oldest_traded_at, history.newest_traded_at ]
    assert_includes history.to_s, "kraken BTC/USD (forward): complete (exhausted), up to"
  end

  test "Gate pages backward by `to` timestamp and stops at short page or 30-day REST limit" do
    exchange = Exchange::Gate.new(%w[BTC_USDT], clock: -> { NOW.to_i })
    assert_equal "backward", exchange.history_direction
    assert_in_delta 0.2, exchange.trades_pause, 0.001

    t_old = (NOW - 31.days).to_i
    trades = [
      { id: "9002", currency_pair: "BTC_USDT", price: "95000", amount: "0.05", side: "buy",
        create_time_ms: "#{(NOW - 60).to_i * 1000}.000" },
      { id: "9001", currency_pair: "BTC_USDT", price: "94900", amount: "0.02", side: "sell",
        create_time_ms: "#{t_old * 1000}.000" }
    ]
    get = ->(_url) { JSON.generate(trades) }

    page = stub_const(Exchange::Gate, :HISTORY_PAGE, 2) { exchange.trades_page("BTC_USDT", get: get) }

    assert_equal 2, page[:prints].size
    assert_equal t_old.to_s, page[:next_cursor]
    assert page[:exhausted]
  end

  test "Gate advances cursor when a full page shares one second and reads through TradeHistory" do
    t0 = (NOW - 120).to_i
    page1 = [
      { id: "202", currency_pair: "BTC_USDT", price: "100", amount: "1", side: "buy",
        create_time_ms: "#{t0 * 1000}.500" },
      { id: "201", currency_pair: "BTC_USDT", price: "99", amount: "1", side: "sell",
        create_time_ms: "#{t0 * 1000}.100" }
    ]
    page2 = [
      { id: "200", currency_pair: "BTC_USDT", price: "98", amount: "1", side: "buy",
        create_time_ms: "#{(t0 - 10) * 1000}.000" }
    ]
    calls = 0
    get = ->(_url) { JSON.generate((calls += 1) == 1 ? page1 : page2) }

    history = TradeHistory.for!([ %w[gate BTC_USDT] ]).sole
    stub_const(Exchange::Gate, :HISTORY_PAGE, 2) do
      TradeHistory.read!([ history ], get: get, pause: ->(_) {}, refresh: false)
    end
    history.reload

    assert_predicate history, :complete?
    assert_equal [ 2, 3, 3 ], [ history.pages, history.trades_read, history.trades_saved ]
    assert_equal [ 200, 202 ], [ history.oldest_trade_id, history.newest_trade_id ]
  end

  test "Crypto.com pages backward by `end_ts` nanoseconds and stops when stalled or short" do
    exchange = Exchange::CryptoCom.new(%w[BTC_USD])
    assert_equal "backward", exchange.history_direction
    assert_in_delta 0.2, exchange.trades_pause, 0.001

    t1_ms = (NOW - 180).to_i * 1000
    t2_ms = (NOW - 60).to_i * 1000
    page1 = [
      { i: "BTC_USD", d: "5002", p: "96000", q: "0.1", s: "BUY", t: t2_ms },
      { i: "BTC_USD", d: "5001", p: "95900", q: "0.2", s: "SELL", t: t1_ms }
    ]
    page2 = [ { i: "BTC_USD", d: "5001", p: "95900", q: "0.2", s: "SELL", t: t1_ms } ]

    get = lambda do |url|
      query = Rack::Utils.parse_query(URI(url).query)
      data = query["end_ts"] ? page2 : page1
      JSON.generate(result: { data: data })
    end

    history = TradeHistory.for!([ %w[cryptocom BTC_USD] ]).sole
    stub_const(Exchange::CryptoCom, :HISTORY_PAGE, 2) do
      TradeHistory.read!([ history ], get: get, pause: ->(_) {}, refresh: false)
    end
    history.reload

    assert_predicate history, :complete?
    assert_predicate history, :source_exhausted?
    assert_equal [ 2, 3, 2 ], [ history.pages, history.trades_read, history.trades_saved ]
    assert_equal [ 5001, 5002 ], [ history.oldest_trade_id, history.newest_trade_id ]
    assert_equal (t1_ms * 1_000_000).to_s, history.cursor
  end

  test "exchanges reject mismatched direction in trades_page" do
    assert_raises(ArgumentError) { Exchange::Coinbase.new([]).trades_page("BTC-USD", direction: "forward", get: ->(_) {}) }
    assert_raises(ArgumentError) { Exchange::Kraken.new([]).trades_page("BTC/USD", direction: "backward", get: ->(_) {}) }
    assert_raises(ArgumentError) { Exchange::Gate.new([]).trades_page("BTC_USDT", direction: "forward", get: ->(_) {}) }
    assert_raises(ArgumentError) { Exchange::CryptoCom.new([]).trades_page("BTC_USD", direction: "forward", get: ->(_) {}) }
  end
end
