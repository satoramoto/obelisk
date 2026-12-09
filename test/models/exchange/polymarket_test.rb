require "test_helper"

class Exchange::PolymarketTest < ActiveSupport::TestCase
  setup do
    @now = Time.utc(2026, 12, 9, 17, 30, 12)
    @polymarket = Exchange::Polymarket.new(%w[100000000001 100000000002], clock: -> { @now })
  end

  test "reports prediction metadata and public CLOB WebSocket settings" do
    assert_equal "polymarket", @polymarket.name
    assert_equal "prediction", @polymarket.asset_class
    assert_equal "USDC", @polymarket.quote
    assert_equal %w[100000000001 USDC], @polymarket.pair("100000000001")
    assert_equal "wss://ws-subscriptions-clob.polymarket.com/ws/market", @polymarket.url
    assert_equal 0, @polymarket.settle
    assert_not @polymarket.polling?
    assert_equal "backward", @polymarket.history_direction
  end

  test "builds market subscriptions and dynamic subscribe/unsubscribe payloads" do
    assert_equal [ { type: "market", assets_ids: %w[100000000001 100000000002] } ], @polymarket.subscriptions
    assert_equal [ { operation: "subscribe", assets_ids: %w[300000000001] } ], @polymarket.subscribe(%w[300000000001])
    assert_equal [ { operation: "unsubscribe", assets_ids: %w[100000000002] } ],
                 @polymarket.unsubscribe(%w[100000000002])
    assert_empty @polymarket.subscribe([])
  end

  test "parses Gamma API binary markets into paired outcome listings with contract metadata" do
    asked = []
    listings = @polymarket.catalog(get: ->(url) { (asked << url) && saved_text("polymarket/gamma_markets") })

    assert_equal 1, asked.size
    assert_includes asked.first, "active=true"
    assert_equal 4, listings.size

    yes_btc, no_btc, yes_fed, no_fed = listings

    assert_equal "100000000001", yes_btc[:symbol]
    assert_equal "USDC", yes_btc[:quote]
    assert_equal "Yes", yes_btc[:contract][:outcome]
    assert_equal "100000000002", yes_btc[:contract][:counterpart_symbol]
    assert_equal "evt-btc-100k", yes_btc[:contract][:event_id]
    assert_equal "open", yes_btc[:contract][:status]
    assert_equal "No", no_btc[:contract][:outcome]
    assert_equal "100000000001", no_btc[:contract][:counterpart_symbol]

    assert_equal "settled", yes_fed[:contract][:status]
    assert_equal "1", yes_fed[:contract][:settlement_price]
    assert_equal "0", no_fed[:contract][:settlement_price]
  end

  test "reads book snapshot, price_change delta, last_trade_price and best_bid_ask messages" do
    book, book_tick = @polymarket.read(saved("polymarket/ws_book"))

    assert_predicate book, :snapshot?
    assert_equal [ [ 0.61, 450.5 ], [ 0.6, 1200.0 ] ], book.bids
    assert_equal [ [ 0.63, 320.0 ], [ 0.64, 800.0 ] ], book.asks
    assert_in_delta 0.61, book_tick.bid, 0.0001
    assert_in_delta 0.63, book_tick.ask, 0.0001
    assert_in_delta 0.62, book_tick.last, 0.0001

    delta, delta_tick = @polymarket.read(saved("polymarket/ws_price_change"))

    assert_not delta.snapshot?
    assert_equal [ [ 0.615, 200.0 ] ], delta.bids
    assert_equal [ [ 0.63, 0.0 ] ], delta.asks
    assert_in_delta 0.615, delta_tick.bid, 0.0001
    assert_in_delta 0.64, delta_tick.ask, 0.0001

    trade = @polymarket.read(saved("polymarket/ws_last_trade_price")).sole

    assert_equal Print.new(key: %w[polymarket 100000000001], at: Time.at(1_796_837_418, 250, :millisecond).utc,
                           price: 0.625, size: 150.0, side: "buy", trade_id: "0xtx998877"), trade

    bba = @polymarket.read(saved("polymarket/ws_best_bid_ask")).sole

    assert_in_delta 0.62, bba.bid, 0.0001
    assert_in_delta 0.635, bba.ask, 0.0001
  end

  test "reads array-wrapped WebSocket messages and paginated trade history" do
    events = @polymarket.read([ saved("polymarket/ws_best_bid_ask"), saved("polymarket/ws_last_trade_price") ])

    assert_equal [ Tick, Print ], events.map(&:class)

    asked = []
    page = @polymarket.trades_page("100000000001", cursor: nil, direction: "backward",
                                                   get: ->(url) { (asked << url) && saved_text("polymarket/trades") })

    assert_equal %w[pm-trade-502 pm-trade-501], page[:prints].map(&:trade_id)
    assert_predicate page[:exhausted], :itself
    assert_nil page[:next_cursor]
    assert_includes asked.first, "asset_id=100000000001"

    span = Time.at(1_796_837_380).utc...Time.at(1_796_837_420).utc
    prints = @polymarket.history("100000000001", span, get: ->(_) { saved_text("polymarket/trades") }).to_a.sole

    assert_equal %w[pm-trade-502 pm-trade-501], prints.map(&:trade_id)
  end
end
