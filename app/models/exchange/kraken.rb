# Kraken's public WebSocket, version 2 (docs/feeds.md, "Kraken"). Its numbers are JSON numbers, not
# strings. Its ticker and book carry a time; a message without one is timed when we read it. Its book keeps only the
# depth subscribed to: a level pushed below it is not sent as removed, so OrderBook trims to DEPTH.
class Exchange::Kraken
  URL = "wss://ws.kraken.com/v2".freeze
  DEPTH = 25
  # The catalog (docs/feeds.md, "Catalogs"): the instrument channel's snapshot, then the connection closes.
  INSTRUMENTS = { method: "subscribe", params: { channel: "instrument", snapshot: true } }.freeze
  CATALOG_WAIT = 20
  # What each channel's data becomes: a method taking one item and whether the message is a snapshot.
  READERS = { "ticker" => :tick, "book" => :book, "trade" => :to_print }.freeze

  attr_accessor :symbols

  def initialize(symbols, clock: -> { Time.current })
    @symbols = symbols
    @clock = clock
  end

  def name = "kraken"
  def url = URL
  def settle = 0
  def depth = DEPTH

  def pair(symbol) = symbol.split("/", 2)

  def subscriptions = subscribe(symbols)

  # What to send to start or stop hearing `list` on a connection already open. Unsubscribing names
  # each channel's parameters as subscribing did.
  def subscribe(list) = channels("subscribe", list)
  def unsubscribe(list) = channels("unsubscribe", list)

  # Every pair Kraken trades now, from its WebSocket's instrument channel: Kraken's REST catalog spells
  # pairs the older way (XBT/USD), this one as the feed does (BTC/USD). { symbol:, base:, quote:, name: nil }.
  def catalog(connect:, **)
    socket = connect.call(URL)
    socket.write_text(JSON.generate(INSTRUMENTS))
    Timeout.timeout(CATALOG_WAIT, WebSocketConnection::Error, "no instrument snapshot in #{CATALOG_WAIT}s") do
      loop do
        message = JSON.parse(socket.read)
        return listings(message) if message["channel"] == "instrument" && message["type"] == "snapshot"
      end
    end
  ensure
    socket&.close
  end

  def listings(message)
    (message.dig("data", "pairs") || []).filter_map do |pair|
      { symbol: pair["symbol"], base: pair["base"], quote: pair["quote"], name: nil } if pair["status"] == "online"
    end
  end

  # A pair's public trades from a time on, oldest first, 1,000 a page (docs/backfill.md, "Kraken").
  # Kraken's REST spells some assets the older way (BTC is XBT, DOGE is XDG) and its pairs without a
  # slash. Each page's `last` is where the next begins, in nanoseconds.
  TRADES = "https://api.kraken.com/0/public/Trades".freeze
  HISTORY_PAGE = 1000
  REST_ASSETS = { "BTC" => "XBT", "DOGE" => "XDG" }.freeze
  # Its public REST allows about one request a second; lifetime history paces more gently.
  def history_pause = 1.0
  def trades_pause = 2.0
  def history_direction = "forward"

  # One page of trades in the standardized TradeHistory contract, paging forward by `since` (nanoseconds).
  def trades_page(symbol, get:, cursor: nil, direction: history_direction)
    raise ArgumentError, "kraken only reads forward" unless direction == "forward"

    since = cursor.presence || "0"
    trades, last = History.attempt { fetch_trades(get, symbol, since) }
    next_cursor = last&.to_s
    exhausted = trades.size < HISTORY_PAGE || next_cursor.blank? || next_cursor == since.to_s
    { prints: trades.map { |trade| rest_print(symbol, trade) }, next_cursor: next_cursor, exhausted: exhausted }
  end

  # Pages of Prints over `span` (a Range of Times), oldest first.
  def history(symbol, span, get:, **)
    Enumerator.new do |pages|
      since = (span.begin.to_r * 1_000_000_000).to_i
      while since
        prints, since = forward(get, symbol, span, since)
        pages << prints if prints.any?
      end
    end
  end

  def rest_pair(symbol) = pair(symbol).map { |asset| REST_ASSETS.fetch(asset, asset) }.join

  def answer(_message) = nil
  def reset! = nil

  def read(message)
    return [] unless (reader = READERS[message["channel"]])

    (message["data"] || []).map { |item| send(reader, item, message["type"] == "snapshot") }
  end

  private

  def channels(method, list)
    return [] if list.empty?

    [ { method: method, params: { channel: "ticker", symbol: list } },
      { method: method, params: { channel: "book", symbol: list, depth: DEPTH } },
      { method: method,
        params: { channel: "trade", symbol: list, snapshot: (false if method == "subscribe") }.compact } ]
  end

  # A ticker's fields, by the Tick's name for each.
  TICKER = { bid: "bid", bid_size: "bid_qty", ask: "ask", ask_size: "ask_qty", last: "last", volume_24h: "volume",
             change_24h: "change_pct" }.freeze

  def tick(ticker, _snapshot)
    Tick.new(key: key(ticker["symbol"]), at: time(ticker),
             **TICKER.transform_values { |field| Exchange.number(ticker[field]) })
  end

  def book(book, snapshot)
    BookChange.new(key: key(book["symbol"]), at: time(book), snapshot: snapshot,
                   bids: levels(book["bids"]), asks: levels(book["asks"]))
  end

  def time(item) = Exchange.time(item["timestamp"]) || @clock.call
  def levels(levels) = (levels || []).map { |level| [ Exchange.number(level["price"]), Exchange.number(level["qty"]) ] }

  def to_print(trade, _snapshot)
    Print.new(key: key(trade["symbol"]), at: Exchange.time(trade["timestamp"]), price: Exchange.number(trade["price"]),
              size: Exchange.number(trade["qty"]), side: trade["side"], trade_id: trade["trade_id"].to_s)
  end

  # One page from `since`: its trades before the span's end, and where the next page begins, nil when
  # this one is the last.
  def forward(get, symbol, span, since)
    trades, last = History.attempt { fetch_trades(get, symbol, since) }
    prints = trades.map { |trade| rest_print(symbol, trade) }
    kept = prints.select { |print| print.at < span.end }
    done = trades.size < HISTORY_PAGE || kept.size < prints.size || last.to_i <= since
    [ kept, (last.to_i unless done) ]
  end

  # One page of the REST trade history: its trades, and `last`. Kraken answers 200 with its error in
  # `error`, as for its rate limit, which raises here so History.attempt tries again. Times are read
  # as decimals, so a trade's time is its microsecond, as the WebSocket's is.
  def fetch_trades(get, symbol, since)
    query = { pair: rest_pair(symbol), since: since, count: HISTORY_PAGE }.to_query
    body = JSON.parse(get.call("#{TRADES}?#{query}"), decimal_class: BigDecimal)
    raise Catalog::Error, "kraken: #{body["error"].join(", ")}" if body["error"].present?

    result = body["result"] || {}
    [ result.except("last").values.first || [], result["last"] ]
  end

  # [price, volume, time, b or s, m or l, misc, trade_id]: b is a buy, s a sell, by the taker as on the WebSocket.
  def rest_print(symbol, (price, volume, time, side, _type, _misc, trade_id))
    Print.new(key: key(symbol), at: Time.at(time.to_r.round(6)).utc, price: Exchange.number(price),
              size: Exchange.number(volume), side: side == "b" ? "buy" : "sell", trade_id: trade_id.to_s)
  end

  def key(symbol) = [ name, symbol ]
end
