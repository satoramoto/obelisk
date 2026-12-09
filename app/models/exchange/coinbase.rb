# Coinbase Advanced Trade's public WebSocket (docs/feeds.md, "Coinbase"). Market data channels need no
# key. One sequence_num counts every message on the connection, across channels; a skipped one means
# the book may be wrong, so it is a gap.
class Exchange::Coinbase
  URL = "wss://advanced-trade-ws.coinbase.com".freeze
  CHANNELS = %w[ticker level2 market_trades].freeze
  # Every product Coinbase lists, public and keyless (docs/feeds.md, "Catalogs").
  CATALOG = "https://api.coinbase.com/api/v3/brokerage/market/products?product_type=SPOT".freeze
  # What each channel's events become: a method taking one event and the message's time. level2
  # arrives on the l2_data channel.
  READERS = { "ticker" => :ticks, "l2_data" => :book, "market_trades" => :prints }.freeze

  attr_accessor :symbols

  def initialize(symbols)
    @symbols = symbols
    @sequence = nil
  end

  def name = "coinbase"
  def url = URL
  def settle = 0

  def pair(symbol) = symbol.split("-", 2)

  # The heartbeats channel keeps a quiet connection open; it carries no market data.
  def subscriptions = subscribe(symbols) + [ { type: "subscribe", channel: "heartbeats" } ]

  # What to send to start or stop hearing `list` on a connection already open.
  def subscribe(list) = channels("subscribe", list)
  def unsubscribe(list) = channels("unsubscribe", list)

  # Every spot product Coinbase trades now, from its catalog: { symbol:, base:, quote:, name: }.
  def catalog(get:, **) = listings(JSON.parse(get.call(CATALOG)))

  # A product's public trades between two times, newest first (docs/backfill.md, "Coinbase"). `end`
  # is in whole seconds, so a page asks up to the end of the second its oldest trade is in, and
  # History leaves out what it already has.
  TRADES = "https://api.coinbase.com/api/v3/brokerage/market/products/%<symbol>s/ticker?%<query>s".freeze
  HISTORY_PAGE = 1000
  # Its public REST allows 10 requests a second; a page every 0.15 s stays under it.
  def history_pause = 0.15

  # Pages of Prints over `span` (a Range of Times), newest first.
  def history(symbol, span, get:, skipped: [ 0 ])
    History.backward(span, page: HISTORY_PAGE, step: 1, skipped: skipped) do |before|
      query = { limit: HISTORY_PAGE, start: span.begin.to_i, end: before.to_i + 1 }.to_query
      body = History.attempt { JSON.parse(get.call(format(TRADES, symbol: symbol, query: query))) }
      (body["trades"] || []).map { |trade| to_print(trade) }
    end
  end

  # A product's trades by id, for its whole history (TradeHistory, docs/history.md): Coinbase Exchange's
  # public REST, which numbers each product's trades 1, 2, 3, ... and pages by id, `after` asking for
  # the ones older than it. Its ids are the ones Advanced Trade's feed and REST send.
  TRADES_BY_ID = "https://api.exchange.coinbase.com/products/%<symbol>s/trades?%<query>s".freeze
  # Its most a page; a shorter page is the product's first.
  TRADES_PAGE = 1000
  # Its public REST is documented elsewhere at 10 requests a second; four a second leaves the feeds and
  # the backfill room under it.
  def trades_pause = 0.25
  def history_direction = "backward"

  # One page of trades in the standardized TradeHistory contract, paging backward by numeric trade id.
  def trades_page(symbol, get:, cursor: nil, direction: history_direction)
    raise ArgumentError, "coinbase only reads backward" unless direction == "backward"

    prints = trades_before(symbol, cursor, get: get)
    next_cursor = prints.map { |print| Integer(print.trade_id) }.min&.to_s
    { prints: prints, next_cursor: next_cursor, exhausted: prints.size < TRADES_PAGE }
  end

  # The page of trades just older than `trade_id` (the newest page when nil), newest first, as Prints.
  def trades_before(symbol, trade_id, get:)
    query = { limit: TRADES_PAGE, after: trade_id }.compact.to_query
    body = History.attempt { JSON.parse(get.call(format(TRADES_BY_ID, symbol: symbol, query: query))) }
    body.map { |trade| trade_print(symbol, trade) }
  end

  def listings(body)
    (body["products"] || []).filter_map do |product|
      next unless tradable?(product)

      { symbol: product["product_id"], base: product["base_currency_id"], quote: product["quote_currency_id"],
        name: product["base_name"].presence }
    end
  end

  def answer(_message) = nil
  def reset! = @sequence = nil

  def read(message)
    follow(message["sequence_num"])
    reader = READERS[message["channel"]]
    return [] unless reader

    (message["events"] || []).flat_map { |event| Array(send(reader, event, message["timestamp"])) }
  end

  private

  def channels(type, list)
    list.empty? ? [] : CHANNELS.map { |channel| { type: type, product_ids: list, channel: channel } }
  end

  # A product with an `alias` is another name for that product's book (BTC-USDC for BTC-USD): its
  # WebSocket messages arrive under the alias's id, so it is listed once, as the alias.
  def tradable?(product)
    product["product_type"] == "SPOT" && product["status"] == "online" && !product["trading_disabled"] &&
      !product["is_disabled"] && product["alias"].blank?
  end

  def follow(sequence)
    return if sequence.nil?
    raise Exchange::Gap, "coinbase sequence #{@sequence} then #{sequence}" if @sequence && sequence != @sequence + 1

    @sequence = sequence
  end

  # A ticker's fields, by the Tick's name for each.
  TICKER = { bid: "best_bid", bid_size: "best_bid_quantity", ask: "best_ask", ask_size: "best_ask_quantity",
             last: "price", volume_24h: "volume_24_h", change_24h: "price_percent_chg_24_h" }.freeze

  def ticks(event, timestamp)
    (event["tickers"] || []).map do |ticker|
      figures = TICKER.transform_values { |field| Exchange.number(ticker[field]) }
      Tick.new(key: key(ticker["product_id"]), at: Exchange.time(timestamp), **figures)
    end
  end

  def book(event, timestamp)
    sides = (event["updates"] || []).group_by { |update| update["side"] }
    BookChange.new(key: key(event["product_id"]), at: Exchange.time(timestamp), snapshot: event["type"] == "snapshot",
                   bids: levels(sides["bid"]), asks: levels(sides["offer"]))
  end

  def levels(updates)
    (updates || []).map { |update| [ Exchange.number(update["price_level"]), Exchange.number(update["new_quantity"]) ] }
  end

  def prints(event, _timestamp)
    (event["trades"] || []).map { |trade| to_print(trade) }
  end

  # The WebSocket's market_trades and the REST ticker send a trade in the same fields.
  def to_print(trade)
    Print.new(key: key(trade["product_id"]), at: Exchange.time(trade["time"]),
              price: Exchange.number(trade["price"]), size: Exchange.number(trade["size"]),
              side: trade["side"].to_s.downcase, trade_id: trade["trade_id"].to_s)
  end

  # A trade from Coinbase Exchange's REST: its `side` is the maker's, as the Advanced Trade REST's is
  # (docs/backfill.md, "What a run tells us"), and its `trade_id` a number.
  def trade_print(symbol, trade)
    Print.new(key: key(symbol), at: Exchange.time(trade["time"]), price: Exchange.number(trade["price"]),
              size: Exchange.number(trade["size"]), side: trade["side"].to_s.downcase, trade_id: trade["trade_id"].to_s)
  end

  def key(symbol) = [ name, symbol ]
end
