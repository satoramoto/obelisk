require "test_helper"

class Exchange::CoinbaseTest < ActiveSupport::TestCase
  setup { @coinbase = Exchange::Coinbase.new(%w[BTC-USD ETH-USD]) }

  test "subscribes to the ticker, level2 and trades of every symbol, and to heartbeats" do
    assert_equal [
      { type: "subscribe", product_ids: %w[BTC-USD ETH-USD], channel: "ticker" },
      { type: "subscribe", product_ids: %w[BTC-USD ETH-USD], channel: "level2" },
      { type: "subscribe", product_ids: %w[BTC-USD ETH-USD], channel: "market_trades" },
      { type: "subscribe", channel: "heartbeats" }
    ], @coinbase.subscriptions
    assert_equal "wss://advanced-trade-ws.coinbase.com", @coinbase.url
  end

  test "unsubscribes from a market's channels on an open connection, and sends nothing for none" do
    assert_equal(%w[ticker level2 market_trades].map do |channel|
      { type: "unsubscribe", product_ids: %w[ETH-USD], channel: channel }
    end, @coinbase.unsubscribe(%w[ETH-USD]))
    assert_empty @coinbase.subscribe([])
  end

  test "reads a ticker's figures exactly" do
    tick = @coinbase.read(saved("coinbase/ticker")).sole

    assert_equal %w[coinbase BTC-USD], tick.key
    assert_equal Time.utc(2026, 12, 1, 18, 30, Rational("37.167359596")), tick.at
    assert_in_delta 96_512.33, tick.bid, 0
    assert_in_delta 0.4125, tick.bid_size, 0
    assert_in_delta 96_512.34, tick.ask, 0
    assert_in_delta 0.02, tick.ask_size, 0
    assert_in_delta 96_512.34, tick.last, 0
    assert_in_delta 8012.45218734, tick.volume_24h, 0
    assert_in_delta 1.2345, tick.change_24h, 0
  end

  test "reads a level2 snapshot and update into book changes, offers as asks" do
    @coinbase.read(saved("coinbase/ticker"))
    snapshot = @coinbase.read(saved("coinbase/l2_snapshot")).sole
    update = @coinbase.read(saved("coinbase/l2_update")).sole

    assert_predicate snapshot, :snapshot?
    assert_equal [ [ 96_512.33, 0.4125 ], [ 96_510.0, 1.5 ] ], snapshot.bids
    assert_equal [ [ 96_512.34, 0.02 ], [ 96_515.1, 0.75 ] ], snapshot.asks
    assert_not update.snapshot?
    assert_equal [ [ 96_510.0, 0.0 ] ], update.bids
    assert_equal [ [ 96_513.0, 0.5 ] ], update.asks
  end

  test "reads market trades, sides as Coinbase reports them" do
    @coinbase.read(saved("coinbase/ticker")) && @coinbase.read(saved("coinbase/l2_snapshot"))
    @coinbase.read(saved("coinbase/l2_update"))
    first, second = @coinbase.read(saved("coinbase/market_trades"))

    assert_equal Print.new(key: %w[coinbase BTC-USD], at: Time.utc(2026, 12, 1, 18, 30, Rational("38.912")),
                           price: 96_512.34, size: 0.015, side: "buy", trade_id: "712345678"), first
    assert_equal "sell", second.side
  end

  test "heartbeats carry nothing" do
    assert_empty Exchange::Coinbase.new([]).read(saved("coinbase/heartbeats"))
  end

  test "a skipped sequence number is a gap" do
    @coinbase.read(saved("coinbase/ticker"))

    error = assert_raises(Exchange::Gap) { @coinbase.read(saved("coinbase/l2_update")) }
    assert_match "sequence 0 then 2", error.message
  end

  test "reads the pair from the symbol" do
    assert_equal %w[BTC USD], @coinbase.pair("BTC-USD")
  end

  SPAN = Time.utc(2026, 12, 1, 18, 29, 30)...Time.utc(2026, 12, 1, 18, 33, 20)

  # Answers every request with one saved page, and keeps the URLs asked for.
  def history(exchange, symbol, page)
    asked = []
    prints = exchange.history(symbol, SPAN, get: ->(url) { (asked << url) && saved_text(page) }).to_a.sole
    [ prints, asked ]
  end

  test "reads its REST trade history as its WebSocket's trades: ids, times and sides as sent" do
    prints, asked = history(@coinbase, "BTC-USD", "coinbase/market_ticker")

    assert_equal %w[712345681 712345680], prints.map(&:trade_id)
    assert_equal [ %w[coinbase BTC-USD], Time.utc(2026, 12, 1, 18, 30, Rational("41.25")), 96_530.01, 0.002, "sell" ],
                 prints.first.to_h.values_at(:key, :at, :price, :size, :side)
    assert_equal [ "https://api.coinbase.com/api/v3/brokerage/market/products/BTC-USD/ticker?" \
                   "end=#{SPAN.end.to_i + 1}&limit=1000&start=#{SPAN.begin.to_i}" ], asked
  end

  test "reads a page of trades by id, older than the one given, as sent: the maker's side, the id a string" do
    asked = []
    get = ->(url) { (asked << url) && saved_text("coinbase/exchange_trades") }
    prints = @coinbase.trades_before("BTC-USD", 1_166_200_200, get: get)

    assert_equal %w[1166200199 1166200198 1166200197], prints.map(&:trade_id)
    at = Time.utc(2026, 12, 5, 5, 57, Rational("6.599548"))

    assert_equal [ %w[coinbase BTC-USD], at, 44_323.0, 0.00022663, "buy" ],
                 prints.first.to_h.values_at(:key, :at, :price, :size, :side)
    assert_equal "sell", prints.last.side
    assert_equal [ "https://api.exchange.coinbase.com/products/BTC-USD/trades?after=1166200200&limit=1000" ], asked
  end

  test "asks for the newest page of trades when there is no id yet" do
    asked = []
    @coinbase.trades_before("BTC-USD", nil, get: ->(url) { (asked << url) && "[]" })

    assert_equal [ "https://api.exchange.coinbase.com/products/BTC-USD/trades?limit=1000" ], asked
  end
end
