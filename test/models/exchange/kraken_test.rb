require "test_helper"

class Exchange::KrakenTest < ActiveSupport::TestCase
  setup do
    @now = Time.utc(2026, 12, 1, 18, 30, 40)
    @kraken = Exchange::Kraken.new(%w[BTC/USD], clock: -> { @now })
  end

  test "subscribes to ticker, the book at its depth, and trades without a snapshot" do
    assert_equal [
      { method: "subscribe", params: { channel: "ticker", symbol: %w[BTC/USD] } },
      { method: "subscribe", params: { channel: "book", symbol: %w[BTC/USD], depth: 25 } },
      { method: "subscribe", params: { channel: "trade", symbol: %w[BTC/USD], snapshot: false } }
    ], @kraken.subscriptions
  end

  test "unsubscribes with the parameters it subscribed with, the book's depth included" do
    assert_equal [
      { method: "unsubscribe", params: { channel: "ticker", symbol: %w[ETH/USD] } },
      { method: "unsubscribe", params: { channel: "book", symbol: %w[ETH/USD], depth: 25 } },
      { method: "unsubscribe", params: { channel: "trade", symbol: %w[ETH/USD] } }
    ], @kraken.unsubscribe(%w[ETH/USD])
  end

  test "reads a ticker's figures exactly, at its timestamp" do
    expected = Tick.new(key: [ "kraken", "BTC/USD" ], at: Time.utc(2026, 12, 1, 18, 30, Rational("39.306835")),
                        bid: 96_501.1, bid_size: 0.8, ask: 96_501.2, ask_size: 1.25, last: 96_501.2,
                        volume_24h: 1532.0115, change_24h: 1.26)

    assert_equal expected, @kraken.read(saved("kraken/ticker")).sole
  end

  test "times a message without a timestamp when it is read" do
    ticker = saved("kraken/ticker")
    ticker["data"].each { |data| data.delete("timestamp") }

    assert_equal @now, @kraken.read(ticker).sole.at
  end

  test "reads a book snapshot and an update" do
    snapshot = @kraken.read(saved("kraken/book_snapshot")).sole
    update = @kraken.read(saved("kraken/book_update")).sole

    assert_predicate snapshot, :snapshot?
    assert_equal Time.utc(2026, 12, 1, 18, 30, Rational("37.512345")), snapshot.at
    assert_equal [ [ 96_501.1, 0.8 ], [ 96_500.0, 2.0 ] ], snapshot.bids
    assert_equal [ [ 96_500.0, 0.0 ] ], update.bids
    assert_equal [ [ 96_503.0, 0.6 ] ], update.asks
    assert_equal Time.utc(2026, 12, 1, 18, 30, Rational("38.123456")), update.at
  end

  test "reads a trade" do
    expected = Print.new(key: [ "kraken", "BTC/USD" ], at: Time.utc(2026, 12, 1, 18, 30, Rational("38.708706")),
                         price: 96_501.2, size: 0.05, side: "buy", trade_id: "81234567")

    assert_equal expected, @kraken.read(saved("kraken/trade")).sole
  end

  test "heartbeats carry nothing and need no answer" do
    assert_empty @kraken.read(saved("kraken/heartbeat"))
    assert_nil @kraken.answer(saved("kraken/heartbeat"))
  end

  SPAN = Time.utc(2026, 12, 1, 18, 29, 30)...Time.utc(2026, 12, 1, 18, 33, 20)

  # Answers every request with one saved page, and keeps the URLs asked for.
  def history(exchange, symbol, page)
    asked = []
    prints = exchange.history(symbol, SPAN, get: ->(url) { (asked << url) && saved_text(page) }).to_a.sole
    [ prints, asked ]
  end

  test "reads its REST trade history as its WebSocket's trades: the same trade, the same id, time and side" do
    prints, asked = history(@kraken, "BTC/USD", "kraken/trades")

    assert_equal @kraken.read(saved("kraken/trade")).sole, prints.first
    assert_equal [ "81234568", Time.utc(2026, 12, 1, 18, 30, Rational("39.1")), 96_499.9, 1.25, "sell" ],
                 prints.last.to_h.values_at(:trade_id, :at, :price, :size, :side)
    assert_equal [ "https://api.kraken.com/0/public/Trades?count=1000&pair=XBTUSD&since=#{SPAN.begin.to_i}000000000" ],
                 asked
  end

  test "asks its REST for a pair in the older spelling" do
    assert_equal(%w[XBTUSD XDGUSD SOLUSD], %w[BTC/USD DOGE/USD SOL/USD].map { |symbol| @kraken.rest_pair(symbol) })
  end

  test "raises the error its REST answers with, so the request is tried again" do
    stub_const(History, :TRIES, 1) do
      error = assert_raises(Catalog::Error) do
        @kraken.history("BTC/USD", SPAN, get: ->(_url) { '{"error":["EAPI:Rate limit exceeded"]}' }).to_a
      end
      assert_equal "kraken: EAPI:Rate limit exceeded", error.message
    end
  end
end
