# Kalshi v2 prediction market feed (docs/prediction-markets.md, "Kalshi"). Dual-mode: polls public
# REST when no API key is configured, and streams authenticated WebSocket v2 (RSA-PSS SHA256) when
# KALSHI_API_KEY_ID and KALSHI_PRIVATE_KEY are present. Cent prices (0..100) normalize to 0.00..1.00 USD.
class Exchange::Kalshi
  URL = "wss://api.elections.kalshi.com/trade-api/ws/v2".freeze
  BASE_REST = "https://api.elections.kalshi.com/trade-api/v2".freeze
  LIMITS = { catalog: 200, pages: 10, history: 1000, trades: 1000, poll: 50 }.freeze
  CHANNELS = %w[ticker orderbook_delta trade].freeze
  STATUS_MAP = { "open" => "open", "active" => "open", "settled" => "settled",
                 "finalized" => "settled", "determined" => "settled" }.freeze
  METADATA = { name: "kalshi", asset_class: "prediction", quote: "USD", url: URL, settle: 0,
               poll_interval: 2, history_pause: 0.15, trades_pause: 0.15, history_direction: "backward" }.freeze
  METADATA.each { |key, value| define_method(key) { value } }

  attr_accessor :symbols

  def initialize(symbols, api_key_id: ENV.fetch("KALSHI_API_KEY_ID", nil),
                 private_key: ENV.fetch("KALSHI_PRIVATE_KEY", nil), clock: -> { Time.current })
    @symbols = symbols
    @auth = Auth.new(api_key_id: api_key_id, private_key: private_key)
    @clock = clock
    reset!
  end

  def polling? = @auth.blank?
  def pair(symbol) = [ symbol, quote ]
  def ws_headers(now: @clock.call) = @auth.ws_headers(now: now)
  def answer(_message) = nil
  def reset! = (@cmd_id = 0) && (@books = {}) && (@seen_trades = {})
  def subscriptions = subscribe(symbols)
  def subscribe(list) = list.empty? ? [] : [ cmd_payload("subscribe", list) ]
  def unsubscribe(list) = list.empty? ? [] : [ cmd_payload("unsubscribe", list) ]
  def listings(markets) = markets.map { |market| listing_for(market) }
  def poll(get:) = symbols.flat_map { |symbol| poll_symbol(symbol, get) }

  # Open markets from public REST v2, paginated by cursor up to LIMITS[:pages].
  def catalog(get:, **)
    cursor = nil
    markets = LIMITS[:pages].times.each_with_object([]) do |_, list|
      body = fetch_json(get, "markets", status: "open", limit: LIMITS[:catalog], cursor: cursor)
      list.concat(body["markets"] || [])
      break list unless (cursor = body["cursor"].presence)
    end
    listings(markets)
  end

  def read(message)
    return [] unless (msg = message["msg"])

    case message["type"]
    when "ticker" then [ to_tick(msg["market_ticker"], msg, trade_time(msg)) ]
    when "orderbook_snapshot" then [ book_snapshot(msg["market_ticker"], msg, @clock.call) ]
    when "orderbook_delta" then [ ws_delta(msg) ]
    when "trade" then [ to_print(msg["market_ticker"], msg) ]
    else []
    end
  end

  # Pages of Prints over `span` (a Range of Times), newest first.
  def history(symbol, span, get:, skipped: [ 0 ])
    History.backward(span, page: LIMITS[:history], step: 1, skipped: skipped) do |before|
      params = { ticker: symbol, limit: LIMITS[:history], min_ts: span.begin.to_i, max_ts: before.to_i + 1 }
      (History.attempt { fetch_json(get, "markets/trades", **params) }["trades"] || []).map { |t| to_print(symbol, t) }
    end
  end

  # Cursor-paginated trade history for lifetime backfill.
  def trades_page(symbol, get:, cursor: nil, **)
    body = History.attempt { fetch_json(get, "markets/trades", ticker: symbol, limit: LIMITS[:trades], cursor: cursor) }
    prints = (body["trades"] || []).map { |trade| to_print(symbol, trade) }
    next_cursor = body["cursor"].presence
    { prints: prints, next_cursor: next_cursor, exhausted: next_cursor.nil? || prints.empty? }
  end

  private

  def cmd_payload(cmd, list) = { id: (@cmd_id += 1), cmd: cmd, params: { channels: CHANNELS, market_tickers: list } }

  def fetch_json(get, path, **params)
    query = params.compact.to_query
    JSON.parse(get.call(query.empty? ? "#{BASE_REST}/#{path}" : "#{BASE_REST}/#{path}?#{query}"))
  end

  def listing_for(market) = { symbol: market["ticker"], base: market["ticker"], quote: quote,
                              name: market["title"], contract: contract_for(market) }

  def contract_for(market) = {
    event_id: market["event_ticker"].to_s, question: market["title"].to_s, outcome: "Yes", counterpart_symbol: nil,
    close_at: Exchange.time(market["close_time"]),
    resolved_at: Exchange.time(market["settlement_ts"] || market["expiration_time"]),
    status: STATUS_MAP.fetch(market["status"].to_s, "closed"), settlement_price: settlement_price(market),
    metadata: contract_metadata(market)
  }

  def contract_metadata(market) = {
    subtitle: market["subtitle"], yes_sub_title: market["yes_sub_title"], no_sub_title: market["no_sub_title"],
    result: market["result"], last_price: cents(market["last_price"]),
    yes_bid: cents(market["yes_bid"]), yes_ask: cents(market["yes_ask"])
  }.compact

  def settlement_price(market)
    value = market["settlement_value"]
    return { "yes" => "1.0", "no" => "0.0" }[market["result"]] if value.nil?

    (BigDecimal(value.to_s) / 100).to_s("F")
  end

  def poll_symbol(symbol, get)
    at = @clock.call
    market = fetch_json(get, "markets/#{symbol}").fetch("market")
    book = fetch_json(get, "markets/#{symbol}/orderbook").fetch("orderbook")
    trades = fetch_json(get, "markets/trades", ticker: symbol, limit: LIMITS[:poll])["trades"] || []
    [ to_tick(symbol, market, at), book_snapshot(symbol, book, at), *unseen_prints(symbol, trades) ]
  end

  def to_tick(symbol, data, at) = Tick.new(**{ key: [ name, symbol ], at: at, bid: cents(data["yes_bid"]),
                                               ask: cents(data["yes_ask"]),
                                               last: cents(data["last_price"] || data["price"]),
                                               volume_24h: Exchange.number(data["volume_24h"] || data["volume"]) })

  def unseen_prints(sym, trades) = trades.filter_map { |t| to_print(sym, t) if seen_trade?(sym, t["trade_id"]) }
  def seen_trade?(sym, id) = (@seen_trades[sym] ||= Set.new).add?(id.to_s)

  def book_snapshot(symbol, book, at)
    bids = (book["yes"] || []).map { |price, size| [ cents(price), Exchange.number(size) ] }
    asks = (book["no"] || []).map { |price, size| [ cents(100 - price), Exchange.number(size) ] }
    @books[symbol] = { "yes" => bids.to_h, "no" => asks.to_h }
    BookChange.new(key: [ name, symbol ], at: at, snapshot: true, bids: bids, asks: asks)
  end

  def ws_delta(msg)
    side = msg["side"].to_s
    level = delta_level(msg["market_ticker"], side, msg["price"], Exchange.number(msg["delta"]))
    BookChange.new(**{ key: [ name, msg["market_ticker"] ], at: trade_time(msg), snapshot: false,
                       bids: side == "yes" ? [ level ] : [], asks: side == "no" ? [ level ] : [] })
  end

  def delta_level(symbol, side, raw_price, delta)
    price = cents(side == "yes" ? raw_price : 100 - raw_price)
    levels = (@books[symbol] ||= { "yes" => {}, "no" => {} })[side]
    size = [ levels.fetch(price, 0.0) + delta, 0.0 ].max
    [ price, size.zero? ? (levels.delete(price) && 0.0) || 0.0 : (levels[price] = size) ]
  end

  def to_print(symbol, trade) = Print.new(**{ key: [ name, symbol ], at: trade_time(trade),
                                              price: cents(trade["yes_price"]), size: Exchange.number(trade["count"]),
                                              side: trade["taker_side"] == "yes" ? "buy" : "sell",
                                              trade_id: trade["trade_id"].to_s })

  def trade_time(trade) = (trade["ts"] ? Time.at(trade["ts"]).utc : Exchange.time(trade["created_time"])) || @clock.call
  def cents(value) = value.nil? ? nil : (Float(value) / 100.0).round(4)
end
