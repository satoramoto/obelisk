require "test_helper"

class Exchange::GateTest < ActiveSupport::TestCase
  setup { @gate = Exchange::Gate.new(%w[PEARL_USDT], clock: -> { 1_796_339_931 }) }

  test "subscribes to the ticker, the best 20 levels of the book and the trades of each market" do
    assert_equal [ { time: 1_796_339_931, channel: "spot.tickers", event: "subscribe", payload: %w[PEARL_USDT] },
                   { time: 1_796_339_931, channel: "spot.order_book", event: "subscribe",
                     payload: %w[PEARL_USDT 20 1000ms] },
                   { time: 1_796_339_931, channel: "spot.trades", event: "subscribe", payload: %w[PEARL_USDT] } ],
                 @gate.subscriptions
    assert_equal 0, @gate.settle
  end

  test "unsubscribes from a market's channels" do
    assert_equal %w[unsubscribe] * 3, @gate.unsubscribe(%w[BTC_USDT]).pluck(:event)
    assert_empty @gate.unsubscribe([])
  end

  test "reads a pair from its symbol" do
    assert_equal %w[PEARL USDT], @gate.pair("PEARL_USDT")
  end

  test "reads a ticker's figures exactly, timed by its message" do
    expected = Tick.new(key: %w[gate PEARL_USDT], at: Time.utc(2026, 12, 3, 23, 18, Rational("53.584")),
                        bid: 1.5621, bid_size: nil, ask: 1.5627, ask_size: nil, last: 1.5617,
                        volume_24h: 4_700_628.7, change_24h: 0.0577)

    assert_equal expected, @gate.read(saved("gate/ticker")).sole
  end

  test "reads every book message as a snapshot of the levels sent" do
    book = @gate.read(saved("gate/order_book")).sole

    assert_predicate book, :snapshot?
    assert_equal %w[gate PEARL_USDT], book.key
    assert_equal Time.utc(2026, 12, 3, 23, 18, Rational("51.399")), book.at
    assert_equal [ [ 1.5617, 326.4 ], [ 1.5614, 64.0 ] ], book.bids
    assert_equal [ [ 1.5627, 21.8 ], [ 1.5629, 19.6 ] ], book.asks
  end

  test "reads a trade to the microsecond" do
    expected = Print.new(key: %w[gate PEARL_USDT], at: Time.at(Rational("1796339931399.721") / 1000).utc,
                         price: 1.5617, size: 7.8, side: "sell", trade_id: "3571836")

    assert_equal expected, @gate.read(saved("gate/trade")).sole
  end

  test "reads nothing from a subscription's answer or a pong" do
    assert_empty @gate.read(saved("gate/subscribed"))
    assert_empty @gate.read(saved("gate/pong"))
    assert_nil @gate.answer(saved("gate/pong"))
  end

  test "lists the pairs Gate trades now, with their names" do
    listings = @gate.catalog(get: ->(_url) { saved_text("gate/currency_pairs") })

    assert_equal [ { symbol: "PEARL_USDT", base: "PEARL", quote: "USDT", name: "Pearl" },
                   { symbol: "BTC_USDT", base: "BTC", quote: "USDT", name: "Bitcoin" } ], listings
  end

  SPAN = Time.utc(2026, 12, 3, 23, 18, 0)...Time.utc(2026, 12, 3, 23, 19, 0)

  test "reads its REST trade history as its WebSocket's trades: the same trade, the same id, time and side" do
    asked = []
    prints = @gate.history("PEARL_USDT", SPAN, get: ->(url) { (asked << url) && saved_text("gate/trades") }).to_a.sole

    assert_equal @gate.read(saved("gate/trade")).sole, prints.last
    assert_equal "3571837", prints.first.trade_id
    assert_equal [ "https://api.gateio.ws/api/v4/spot/trades?currency_pair=PEARL_USDT&from=#{SPAN.begin.to_i}" \
                   "&limit=1000&to=#{SPAN.end.to_i}" ], asked
  end
end
