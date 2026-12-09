require "test_helper"
require "base64"
require "openssl"

class Exchange::KalshiTest < ActiveSupport::TestCase
  setup do
    @now = Time.utc(2026, 12, 9, 17, 30, 12)
    @kalshi = Exchange::Kalshi.new(%w[KXBTC-26DEC31-B100000], api_key_id: nil, private_key: nil, clock: -> { @now })
  end

  test "reports prediction metadata and defaults to keyless polling mode" do
    assert_equal "kalshi", @kalshi.name
    assert_equal "prediction", @kalshi.asset_class
    assert_equal "USD", @kalshi.quote
    assert_equal %w[KXBTC-26DEC31-B100000 USD], @kalshi.pair("KXBTC-26DEC31-B100000")
    assert_predicate @kalshi, :polling?
    assert_equal "backward", @kalshi.history_direction
    assert_operator @kalshi.history_pause, :positive?
    assert_operator @kalshi.trades_pause, :positive?
  end

  test "paginates open catalog markets and normalizes cent prices to USD decimals" do
    asked = []
    get = lambda do |url|
      asked << url
      url.include?("cursor=") ? saved_text("kalshi/markets_page2") : saved_text("kalshi/markets")
    end

    listings = @kalshi.catalog(get: get)

    assert_equal 2, asked.size
    assert_equal %w[KXBTC-26DEC31-B100000 KXFED-26DEC-T425 KXETH-26DEC31-B5000], listings.pluck(:symbol)
    btc = listings.first
    fed = listings.second

    assert_equal "USD", btc[:quote]
    assert_equal "open", btc[:contract][:status]
    assert_in_delta 0.61, btc[:contract][:metadata][:yes_bid], 0.0001
    assert_in_delta 0.63, btc[:contract][:metadata][:yes_ask], 0.0001
    assert_equal "settled", fed[:contract][:status]
    assert_equal "1.0", fed[:contract][:settlement_price]
  end

  test "polls public REST for ticker, orderbook and deduplicated trades in keyless mode" do
    get = lambda do |url|
      if url.include?("/orderbook") then saved_text("kalshi/orderbook")
      elsif url.include?("/markets/trades") then saved_text("kalshi/trades")
      else saved_text("kalshi/market")
      end
    end

    events = @kalshi.poll(get: get)
    tick = events.find { |e| e.is_a?(Tick) }
    book = events.find { |e| e.is_a?(BookChange) }
    prints = events.select { |e| e.is_a?(Print) }

    assert_in_delta 0.61, tick.bid, 0.0001
    assert_in_delta 0.63, tick.ask, 0.0001
    assert_in_delta 0.62, tick.last, 0.0001
    assert_predicate book, :snapshot?
    assert_equal [ [ 0.61, 250.0 ], [ 0.6, 500.0 ] ], book.bids
    assert_equal [ [ 0.63, 180.0 ], [ 0.64, 400.0 ] ], book.asks
    assert_equal %w[k-trade-902 k-trade-901], prints.map(&:trade_id)
    assert_equal %w[buy sell], prints.map(&:side)

    second_poll = @kalshi.poll(get: get)

    assert_empty(second_poll.select { |e| e.is_a?(Print) })
  end

  test "switches to authenticated WebSocket mode and signs RSA-PSS SHA256 headers when keys are present" do
    rsa = OpenSSL::PKey::RSA.generate(2048)
    ws = Exchange::Kalshi.new(%w[KXBTC-26DEC31-B100000], api_key_id: "key-123",
                                                         private_key: rsa.to_pem, clock: -> { @now })

    assert_not ws.polling?
    assert_equal "wss://api.elections.kalshi.com/trade-api/ws/v2", ws.url

    headers = ws.ws_headers(now: @now)
    expected_ts = (@now.to_r * 1000).to_i.to_s
    sig = Base64.strict_decode64(headers["KALSHI-ACCESS-SIGNATURE"])

    assert_equal "key-123", headers["KALSHI-ACCESS-KEY"]
    assert_equal expected_ts, headers["KALSHI-ACCESS-TIMESTAMP"]
    assert rsa.public_key.verify_pss("SHA256", sig, "#{expected_ts}GET/trade-api/ws/v2",
                                     salt_length: :digest, mgf1_hash: "SHA256")
  end

  test "builds WebSocket subscribe/unsubscribe commands and reads ticker, book and trade messages" do
    sub = @kalshi.subscriptions.sole
    unsub = @kalshi.unsubscribe(%w[KXBTC-26DEC31-B100000]).sole

    assert_equal "subscribe", sub[:cmd]
    assert_equal %w[ticker orderbook_delta trade], sub[:params][:channels]
    assert_equal "unsubscribe", unsub[:cmd]
    assert_empty @kalshi.subscribe([])

    tick = @kalshi.read(saved("kalshi/ws_ticker")).sole
    snapshot = @kalshi.read(saved("kalshi/ws_orderbook_snapshot")).sole
    delta = @kalshi.read(saved("kalshi/ws_orderbook_delta")).sole
    trade = @kalshi.read(saved("kalshi/ws_trade")).sole

    assert_in_delta 0.61, tick.bid, 0.0001
    assert_in_delta 0.63, tick.ask, 0.0001
    assert_predicate snapshot, :snapshot?
    assert_not delta.snapshot?
    assert_equal [ [ 0.61, 150.0 ] ], delta.bids
    assert_equal "k-ws-1001", trade.trade_id
    assert_in_delta 0.63, trade.price, 0.0001
    assert_equal "buy", trade.side
  end

  test "reads paginated trade history via trades_page and history" do
    asked = []
    get = ->(url) { (asked << url) && saved_text("kalshi/trades") }

    page = @kalshi.trades_page("KXBTC-26DEC31-B100000", cursor: "prev", direction: "backward", get: get)

    assert_equal %w[k-trade-902 k-trade-901], page[:prints].map(&:trade_id)
    assert_equal "c2VjcmV0LWN1cnNvcg==", page[:next_cursor]
    assert_not page[:exhausted]
    assert_includes asked.first, "cursor=prev"
    assert_includes asked.first, "ticker=KXBTC-26DEC31-B100000"

    span = Time.utc(2026, 12, 9, 17, 29)...Time.utc(2026, 12, 9, 17, 31)
    prints = @kalshi.history("KXBTC-26DEC31-B100000", span, get: ->(_) { saved_text("kalshi/trades") }).to_a.sole

    assert_equal %w[k-trade-902 k-trade-901], prints.map(&:trade_id)
  end
end
