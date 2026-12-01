# Coinbase Advanced Trade's public WebSocket (docs/feeds.md, "Coinbase"). Market data channels need no
# key. One sequence_num counts every message on the connection, across channels; a skipped one means
# the book may be wrong, so it is a gap.
class Exchange::Coinbase
  URL = "wss://advanced-trade-ws.coinbase.com".freeze
  CHANNELS = %w[ticker level2 market_trades].freeze
  # What each channel's events become: a method taking one event and the message's time. level2
  # arrives on the l2_data channel.
  READERS = { "ticker" => :ticks, "l2_data" => :book, "market_trades" => :prints }.freeze

  attr_reader :symbols

  def initialize(symbols)
    @symbols = symbols
    @sequence = nil
  end

  def name = "coinbase"
  def url = URL
  def settle = 0

  def pair(symbol) = symbol.split("-", 2)

  # The heartbeats channel keeps a quiet connection open; it carries no market data.
  def subscriptions
    CHANNELS.map { |channel| { type: "subscribe", product_ids: symbols, channel: channel } } +
      [ { type: "subscribe", channel: "heartbeats" } ]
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
    (event["trades"] || []).map do |trade|
      Print.new(key: key(trade["product_id"]), at: Exchange.time(trade["time"]),
                price: Exchange.number(trade["price"]), size: Exchange.number(trade["size"]),
                side: trade["side"].to_s.downcase, trade_id: trade["trade_id"].to_s)
    end
  end

  def key(symbol) = [ name, symbol ]
end
