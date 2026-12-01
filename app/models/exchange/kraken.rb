# Kraken's public WebSocket, version 2 (docs/feeds.md, "Kraken"). Its numbers are JSON numbers, not
# strings. Its ticker and book carry a time; a message without one is timed when we read it. Its book keeps only the
# depth subscribed to: a level pushed below it is not sent as removed, so OrderBook trims to DEPTH.
class Exchange::Kraken
  URL = "wss://ws.kraken.com/v2".freeze
  DEPTH = 25
  # What each channel's data becomes: a method taking one item and whether the message is a snapshot.
  READERS = { "ticker" => :tick, "book" => :book, "trade" => :to_print }.freeze

  attr_reader :symbols

  def initialize(symbols, clock: -> { Time.current })
    @symbols = symbols
    @clock = clock
  end

  def name = "kraken"
  def url = URL
  def settle = 0
  def depth = DEPTH

  def pair(symbol) = symbol.split("/", 2)

  def subscriptions
    [
      { method: "subscribe", params: { channel: "ticker", symbol: symbols } },
      { method: "subscribe", params: { channel: "book", symbol: symbols, depth: DEPTH } },
      { method: "subscribe", params: { channel: "trade", symbol: symbols, snapshot: false } }
    ]
  end

  def answer(_message) = nil
  def reset! = nil

  def read(message)
    reader = READERS[message["channel"]]
    return [] unless reader

    (message["data"] || []).map { |item| send(reader, item, message["type"] == "snapshot") }
  end

  private

  # A ticker's fields, by the Tick's name for each.
  TICKER = { bid: "bid", bid_size: "bid_qty", ask: "ask", ask_size: "ask_qty", last: "last", volume_24h: "volume",
             change_24h: "change_pct" }.freeze

  def tick(ticker, _snapshot)
    figures = TICKER.transform_values { |field| Exchange.number(ticker[field]) }
    Tick.new(key: key(ticker["symbol"]), at: time(ticker), **figures)
  end

  def book(book, snapshot)
    BookChange.new(key: key(book["symbol"]), at: time(book), snapshot: snapshot,
                   bids: levels(book["bids"]), asks: levels(book["asks"]))
  end

  def time(item) = Exchange.time(item["timestamp"]) || @clock.call

  def levels(levels)
    (levels || []).map { |level| [ Exchange.number(level["price"]), Exchange.number(level["qty"]) ] }
  end

  def to_print(trade, _snapshot)
    Print.new(key: key(trade["symbol"]), at: Exchange.time(trade["timestamp"]), price: Exchange.number(trade["price"]),
              size: Exchange.number(trade["qty"]), side: trade["side"], trade_id: trade["trade_id"].to_s)
  end

  def key(symbol) = [ name, symbol ]
end
