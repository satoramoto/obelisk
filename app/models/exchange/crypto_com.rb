# Crypto.com Exchange's public market WebSocket, version 1 (docs/feeds.md, "Crypto.com"). It asks for
# a pause of a second after connecting before the first request (`settle`), and sends a heartbeat that
# must be answered with the same id, or it closes the connection. Each book update names the update
# before it (`pu`); one that does not follow the last is a gap.
class Exchange::CryptoCom
  URL = "wss://stream.crypto.com/exchange/v1/market".freeze
  DEPTH = 10
  # Every instrument Crypto.com lists, public and keyless (docs/feeds.md, "Catalogs").
  CATALOG = "https://api.crypto.com/exchange/v1/public/get-instruments".freeze

  attr_accessor :symbols

  def initialize(symbols, clock: -> { (Time.current.to_f * 1000).to_i })
    @symbols = symbols
    @clock = clock
    @updates = {}
  end

  def name = "cryptocom"
  def url = URL
  def settle = 1
  def depth = DEPTH

  def pair(symbol) = symbol.split("_", 2)

  def subscriptions = subscribe(symbols)

  # What to send to start or stop hearing `list` on a connection already open.
  def subscribe(list) = request("subscribe", list)
  def unsubscribe(list) = request("unsubscribe", list)

  # Every spot pair Crypto.com trades now, from its catalog: { symbol:, base:, quote:, name: nil }.
  def catalog(get:, **) = listings(JSON.parse(get.call(CATALOG)))

  # An instrument's public trades between two times, newest first (docs/backfill.md, "Crypto.com"), at
  # most 150 a page. The times are nanoseconds; a page asks up to the end of the millisecond its
  # oldest trade is in, as `t` is milliseconds, and History leaves out what it already has.
  TRADES = "https://api.crypto.com/exchange/v1/public/get-trades".freeze
  HISTORY_PAGE = 150
  def history_pause = 0.1
  def trades_pause = 0.2
  def history_direction = "backward"

  # One page of trades in the standardized TradeHistory contract, paging backward by `end_ts` (nanoseconds).
  def trades_page(symbol, get:, cursor: nil, direction: history_direction)
    raise ArgumentError, "cryptocom only reads backward" unless direction == "backward"

    prints = fetch_trades(symbol, cursor, get)
    return { prints: [], next_cursor: nil, exhausted: true } if prints.empty?

    oldest_ns = prints.map { |print| nanoseconds(print.at) }.min
    stalled = cursor.present? && oldest_ns >= Integer(cursor)
    { prints: prints, next_cursor: oldest_ns.to_s, exhausted: stalled || prints.size < HISTORY_PAGE }
  end

  # Pages of Prints over `span` (a Range of Times), newest first.
  def history(symbol, span, get:, skipped: [ 0 ])
    History.backward(span, page: HISTORY_PAGE, step: 0.001, skipped: skipped) do |before|
      query = { instrument_name: symbol, count: HISTORY_PAGE, start_ts: nanoseconds(span.begin),
                end_ts: ((before.to_r * 1000).floor + 1) * 1_000_000 }.to_query
      body = History.attempt { JSON.parse(get.call("#{TRADES}?#{query}")) }
      (body.dig("result", "data") || []).map { |trade| to_print(symbol, trade) }
    end
  end

  def listings(body)
    (body.dig("result", "data") || []).filter_map do |instrument|
      next unless instrument["inst_type"] == "CCY_PAIR" && instrument["tradable"]

      { symbol: instrument["symbol"], base: instrument["base_ccy"], quote: instrument["quote_ccy"], name: nil }
    end
  end

  def answer(message)
    { id: message["id"], method: "public/respond-heartbeat" } if message["method"] == "public/heartbeat"
  end

  def reset! = @updates.clear

  # What each channel's data becomes: a method taking the instrument and one item of data.
  READERS = { "ticker" => :tick, "book" => :snapshot, "book.update" => :update, "trade" => :to_print }.freeze

  def read(message)
    result = message["result"]
    reader = READERS[result["channel"]] if message["method"] == "subscribe" && result
    return [] unless reader

    (result["data"] || []).map { |item| send(reader, result["instrument_name"], item) }
  end

  private

  def request(method, list)
    return [] if list.empty?

    channels = list.flat_map { |symbol| [ "ticker.#{symbol}", "book.#{symbol}.#{DEPTH}", "trade.#{symbol}" ] }
    [ { id: 1, method: method, params: { channels: channels }, nonce: @clock.call } ]
  end

  # A ticker's fields, by the Tick's name for each.
  TICKER = { bid: "b", bid_size: "bs", ask: "k", ask_size: "ks", last: "a", volume_24h: "v" }.freeze

  def tick(_symbol, ticker)
    figures = TICKER.transform_values { |field| Exchange.number(ticker[field]) }
    Tick.new(key: key(ticker["i"]), at: Exchange.time(ticker["t"]), change_24h: percent(ticker["c"]), **figures)
  end

  # Crypto.com gives the 24h change as a fraction; a Tick's is in percent.
  def percent(fraction) = Exchange.number(fraction)&.*(100)

  def snapshot(symbol, book)
    @updates[symbol] = book["u"]
    BookChange.new(key: key(symbol), at: Exchange.time(book["t"]), snapshot: true, bids: levels(book["bids"]),
                   asks: levels(book["asks"]))
  end

  def update(symbol, book)
    last = @updates[symbol]
    if last && book["pu"] != last
      raise Exchange::Gap,
            "cryptocom #{symbol} update #{book["u"]} follows #{book["pu"]}, not #{last}"
    end

    @updates[symbol] = book["u"]
    change = book["update"] || {}
    BookChange.new(key: key(symbol), at: Exchange.time(book["t"]), snapshot: false, bids: levels(change["bids"]),
                   asks: levels(change["asks"]))
  end

  # Each level is [price, size, number of orders].
  def levels(levels)
    (levels || []).map { |price, size| [ Exchange.number(price), Exchange.number(size) ] }
  end

  def to_print(_symbol, trade)
    Print.new(key: key(trade["i"]), at: Exchange.time(trade["t"]), price: Exchange.number(trade["p"]),
              size: Exchange.number(trade["q"]), side: trade["s"].to_s.downcase, trade_id: trade["d"].to_s)
  end

  def fetch_trades(symbol, cursor, get)
    query = { instrument_name: symbol, count: HISTORY_PAGE, end_ts: (Integer(cursor) if cursor.present?) }.compact
    body = History.attempt { JSON.parse(get.call("#{TRADES}?#{query.to_query}")) }
    (body.dig("result", "data") || []).map { |trade| to_print(symbol, trade) }
  end

  def nanoseconds(time) = (time.to_r * 1_000_000_000).to_i

  def key(symbol) = [ name, symbol ]
end
