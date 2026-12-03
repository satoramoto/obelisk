require "test_helper"

class Exchange::CryptoComTest < ActiveSupport::TestCase
  setup { @crypto = Exchange::CryptoCom.new(%w[BTC_USD], clock: -> { 1_796_149_837_000 }) }

  test "subscribes to every channel in one request, after a second's pause" do
    assert_equal [ { id: 1, method: "subscribe", params: { channels: %w[ticker.BTC_USD book.BTC_USD.10 trade.BTC_USD] },
                     nonce: 1_796_149_837_000 } ], @crypto.subscriptions
    assert_equal 1, @crypto.settle
  end

  test "unsubscribes from a market's channels in one request" do
    channels = %w[ticker.ETH_USD book.ETH_USD.10 trade.ETH_USD]
    assert_equal [ { id: 1, method: "unsubscribe", params: { channels: channels },
                     nonce: 1_796_149_837_000 } ], @crypto.unsubscribe(%w[ETH_USD])
  end

  test "answers a heartbeat with its id" do
    assert_equal({ id: 1_796_149_840_000, method: "public/respond-heartbeat" },
                 @crypto.answer(saved("cryptocom/heartbeat")))
    assert_empty @crypto.read(saved("cryptocom/heartbeat"))
  end

  test "reads a ticker's figures exactly" do
    expected = Tick.new(key: %w[cryptocom BTC_USD], at: Time.utc(2026, 12, 1, 18, 30, Rational("37.1")),
                        bid: 96_498.1, bid_size: 0.31, ask: 96_499.0, ask_size: 0.2,
                        last: 96_498.5, volume_24h: 2301.5024, change_24h: 1.25)

    assert_equal expected, @crypto.read(saved("cryptocom/ticker")).sole
  end

  test "reads a book snapshot and the update that follows it" do
    snapshot = @crypto.read(saved("cryptocom/book_snapshot")).sole
    update = @crypto.read(saved("cryptocom/book_update")).sole

    assert_predicate snapshot, :snapshot?
    assert_equal [ [ 96_498.1, 0.31 ], [ 96_490.0, 0.9 ] ], snapshot.bids
    assert_equal [ [ 96_499.0, 0.2 ], [ 96_502.5, 1.1 ] ], snapshot.asks
    assert_equal [ [ 96_495.0, 0.4 ] ], update.bids
    assert_equal [ [ 96_502.5, 0.0 ] ], update.asks
  end

  test "an update that does not follow the last is a gap" do
    @crypto.read(saved("cryptocom/book_snapshot"))
    @crypto.read(saved("cryptocom/book_update"))

    assert_raises(Exchange::Gap) { @crypto.read(saved("cryptocom/book_update")) }
  end

  test "reads a trade" do
    expected = Print.new(key: %w[cryptocom BTC_USD], at: Time.utc(2026, 12, 1, 18, 30, Rational("38.462")),
                         price: 96_498.5, size: 0.01, side: "sell", trade_id: "4611686018439397540")

    assert_equal expected, @crypto.read(saved("cryptocom/trade")).sole
  end

  SPAN = Time.utc(2026, 12, 1, 18, 29, 30)...Time.utc(2026, 12, 1, 18, 33, 20)

  # Answers every request with one saved page, and keeps the URLs asked for.
  def history(exchange, symbol, page)
    asked = []
    prints = exchange.history(symbol, SPAN, get: ->(url) { (asked << url) && saved_text(page) }).to_a.sole
    [ prints, asked ]
  end

  test "reads its REST trade history as its WebSocket's trades: the same trade, the same id, time and side" do
    prints, asked = history(@crypto, "BTC_USD", "cryptocom/get_trades")

    assert_equal @crypto.read(saved("cryptocom/trade")).sole, prints.last
    assert_equal %w[4611686018439397541 buy], prints.first.to_h.values_at(:trade_id, :side)
    assert_equal [ "https://api.crypto.com/exchange/v1/public/get-trades?count=150" \
                   "&end_ts=#{(SPAN.end.to_i * 1000) + 1}000000&instrument_name=BTC_USD" \
                   "&start_ts=#{SPAN.begin.to_i}000000000" ], asked
  end
end
