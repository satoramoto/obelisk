# Gate's public spot WebSocket, version 4 (docs/feeds.md, "Gate"), read-only: Gate is watched for where
# PEARL and other coins trade against USDT, not traded on. Its numbers are strings. Its book channel
# (`spot.order_book`) sends the best DEPTH levels whole at each push, so every book message is a
# snapshot and there is no sequence to lose. Its ticker carries no time of its own; it is timed by the
# message's `time_ms`.
class Exchange::Gate
  URL = "wss://api.gateio.ws/ws/v4/".freeze
  DEPTH = 20
  # How often the book channel may push: the slowest Gate offers, as the Desk draws once a second.
  BOOK_SPEED = "1000ms".freeze
  # Every spot pair Gate lists, public and keyless (docs/feeds.md, "Catalogs").
  CATALOG = "https://api.gateio.ws/api/v4/spot/currency_pairs".freeze
  CHANNELS = %w[spot.tickers spot.order_book spot.trades].freeze

  attr_accessor :symbols

  def initialize(symbols, clock: -> { Time.current.to_i })
    @symbols = symbols
    @clock = clock
  end

  def name = "gate"
  def url = URL
  def settle = 0
  def depth = DEPTH

  def pair(symbol) = symbol.split("_", 2)

  def subscriptions = subscribe(symbols)

  # What to send to start or stop hearing `list` on a connection already open: one request a channel
  # and market, as the book channel takes one market a request.
  def subscribe(list) = requests("subscribe", list)
  def unsubscribe(list) = requests("unsubscribe", list)

  # Every spot pair Gate trades now, from its catalog: { symbol:, base:, quote:, name: }.
  def catalog(get:, **) = listings(JSON.parse(get.call(CATALOG)))

  def listings(pairs)
    pairs.filter_map do |pair|
      next unless pair["trade_status"] == "tradable"

      { symbol: pair["id"], base: pair["base"], quote: pair["quote"], name: pair["base_name"] }
    end
  end

  # A pair's public trades up to a time, newest first, at most 1,000 a page (docs/backfill.md, "Gate").
  # `to` is in whole seconds, so a page asks up to the end of the second its oldest trade is in, and
  # History leaves out what it already has.
  TRADES = "https://api.gateio.ws/api/v4/spot/trades".freeze
  HISTORY_PAGE = 1000
  # Gate's public REST trade history reaches 30 days back.
  HISTORY_RETENTION = 30 * 86_400
  # Gate's public REST allows 200 requests in 10 seconds; one in ten a second stays well inside it.
  def history_pause = 0.1
  def trades_pause = 0.2
  def history_direction = "backward"

  # One page of trades in the standardized TradeHistory contract, paging backward by `to` (seconds).
  def trades_page(symbol, get:, cursor: nil, direction: history_direction)
    raise ArgumentError, "gate only reads backward" unless direction == "backward"

    to = cursor.present? ? Integer(cursor) : @clock.call
    prints = fetch_trades(symbol, to, get)
    return { prints: [], next_cursor: nil, exhausted: true } if prints.empty?

    next_to = next_cursor_for(prints, to)
    exhausted = prints.size < HISTORY_PAGE || next_to <= @clock.call - HISTORY_RETENTION
    { prints: prints, next_cursor: next_to.to_s, exhausted: exhausted }
  end

  # Pages of Prints over `span` (a Range of Times), newest first.
  def history(symbol, span, get:, skipped: [ 0 ])
    History.backward(span, page: HISTORY_PAGE, step: 1, skipped: skipped) do |before|
      query = { currency_pair: symbol, limit: HISTORY_PAGE, from: span.begin.to_i, to: before.to_r.ceil }.to_query
      History.attempt { JSON.parse(get.call("#{TRADES}?#{query}")) }.map { |trade| to_print(trade) }
    end
  end

  def answer(_message) = nil
  def reset! = nil

  # What each channel's update becomes: a method taking the message.
  READERS = { "spot.tickers" => :tick, "spot.order_book" => :book, "spot.trades" => :trade }.freeze

  def read(message)
    reader = READERS[message["channel"]] if message["event"] == "update" && message["result"]
    reader ? [ send(reader, message) ] : []
  end

  private

  def requests(event, list)
    list.flat_map do |symbol|
      CHANNELS.map do |channel|
        payload = channel == "spot.order_book" ? [ symbol, DEPTH.to_s, BOOK_SPEED ] : [ symbol ]
        { time: @clock.call, channel: channel, event: event, payload: payload }
      end
    end
  end

  # Gate's ticker gives the best bid and ask without their sizes, and the 24h change in percent.
  def tick(message)
    ticker = message["result"]
    Tick.new(key: key(ticker["currency_pair"]), at: Exchange.time(message["time_ms"]),
             bid: Exchange.number(ticker["highest_bid"]), bid_size: nil, ask: Exchange.number(ticker["lowest_ask"]),
             ask_size: nil, last: Exchange.number(ticker["last"]), volume_24h: Exchange.number(ticker["base_volume"]),
             change_24h: Exchange.number(ticker["change_percentage"]))
  end

  def book(message)
    book = message["result"]
    BookChange.new(key: key(book["s"]), at: Exchange.time(book["t"]), snapshot: true, bids: levels(book["bids"]),
                   asks: levels(book["asks"]))
  end

  def levels(levels) = (levels || []).map { |price, size| [ Exchange.number(price), Exchange.number(size) ] }

  def trade(message) = to_print(message["result"])

  # The WebSocket's and the REST's trades are one shape: `create_time_ms` is milliseconds with the
  # microseconds after the point, as a string.
  def to_print(trade)
    Print.new(key: key(trade["currency_pair"]), at: Time.at(Rational(trade["create_time_ms"]) / 1000).utc,
              price: Exchange.number(trade["price"]), size: Exchange.number(trade["amount"]), side: trade["side"],
              trade_id: trade["id"].to_s)
  end

  def fetch_trades(symbol, to, get)
    query = { currency_pair: symbol, limit: HISTORY_PAGE, to: to }.to_query
    History.attempt { JSON.parse(get.call("#{TRADES}?#{query}")) }.map { |trade| to_print(trade) }
  end

  def next_cursor_for(prints, to)
    oldest = prints.map { |print| print.at.to_i }.min
    oldest < to ? oldest : to - 1
  end

  def key(symbol) = [ name, symbol ]
end
