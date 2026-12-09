# Polymarket's public CLOB WebSocket and Gamma/Data REST APIs (docs/prediction-markets.md, "Polymarket").
# Each binary market has two CLOB token ids (Yes / No), quoted in USDC with prices in [0, 1].
class Exchange::Polymarket
  URL = "wss://ws-subscriptions-clob.polymarket.com/ws/market".freeze
  CATALOG = "https://gamma-api.polymarket.com/markets".freeze
  TRADES = "https://data-api.polymarket.com/trades".freeze
  LIMITS = { catalog: 100, pages: 10, history: 500, trades: 500 }.freeze
  METADATA = { name: "polymarket", asset_class: "prediction", quote: "USDC", url: URL, settle: 0,
               polling?: false, history_pause: 0.2, trades_pause: 0.25, history_direction: "backward" }.freeze
  METADATA.each { |key, value| define_method(key) { value } }

  attr_accessor :symbols

  def initialize(symbols, clock: -> { Time.current })
    @symbols = symbols
    @clock = clock
  end

  def pair(symbol) = [ symbol, quote ]
  def answer(_message) = nil
  def reset! = nil
  def subscriptions = symbols.empty? ? [] : [ { type: "market", assets_ids: symbols } ]
  def subscribe(list) = list.empty? ? [] : [ { operation: "subscribe", assets_ids: list } ]
  def unsubscribe(list) = list.empty? ? [] : [ { operation: "unsubscribe", assets_ids: list } ]
  def listings(markets) = markets.flat_map { |market| binary_listings(market) }
  def read(message) = Array.wrap(message).flat_map { |entry| read_entry(entry) }

  # Active binary markets from the Gamma API, expanded to one listing per CLOB outcome token.
  def catalog(get:, **)
    markets = LIMITS[:pages].times.each_with_object([]) do |page, list|
      query = { active: true, closed: false, limit: LIMITS[:catalog], offset: page * LIMITS[:catalog] }.to_query
      batch = JSON.parse(get.call("#{CATALOG}?#{query}"))
      list.concat(batch)
      break list if batch.size < LIMITS[:catalog]
    end
    listings(markets)
  end

  # Pages of Prints over `span` (a Range of Times), newest first.
  def history(symbol, span, get:, skipped: [ 0 ])
    History.backward(span, page: LIMITS[:history], step: 1, skipped: skipped) do |before|
      query = { asset_id: symbol, limit: LIMITS[:history], before: before.to_i + 1 }.to_query
      extract_trades(History.attempt { JSON.parse(get.call("#{TRADES}?#{query}")) }).map { |t| to_print(symbol, t) }
    end
  end

  # Cursor-paginated trade history for lifetime backfill; cursor is the offset string or API cursor.
  def trades_page(symbol, get:, cursor: nil, **)
    offset = cursor.to_i
    query = { asset_id: symbol, limit: LIMITS[:trades], offset: offset }.to_query
    body = History.attempt { JSON.parse(get.call("#{TRADES}?#{query}")) }
    prints = extract_trades(body).map { |trade| to_print(symbol, trade) }
    next_cursor = next_page_cursor(body, offset, prints.size)
    { prints: prints, next_cursor: next_cursor, exhausted: next_cursor.nil? || prints.size < LIMITS[:trades] }
  end

  private

  def read_entry(entry)
    case entry["event_type"]
    when "book" then book(entry)
    when "price_change" then price_change(entry)
    when "last_trade_price" then [ to_print(entry["asset_id"], entry) ]
    when "best_bid_ask" then [ best_tick(entry["asset_id"], parse_time(entry["timestamp"]) || @clock.call, entry) ]
    else []
    end
  end

  def binary_listings(market)
    tokens, outcomes, prices = %w[clobTokenIds outcomes outcomePrices].map { |k| parse_list(market[k]) }
    return [] unless tokens.size == 2 && outcomes.size == 2

    tokens.each_with_index.map { |t, i| outcome_listing(market, t, tokens[1 - i], [ outcomes[i], prices[i] ]) }
  end

  def outcome_listing(market, token, counterpart, pair)
    status = market["umaResolutionStatus"] == "resolved" ? "settled" : (market["closed"] && "closed") || "open"
    { symbol: token, base: token, quote: quote, name: market["question"],
      contract: contract_base(market, status).merge(
        outcome: pair[0].to_s, counterpart_symbol: counterpart,
        settlement_price: status == "settled" ? pair[1]&.to_s : nil
      ) }
  end

  def contract_base(market, status) = {
    event_id: (market.dig("events", 0, "id") || market["conditionId"] || market["id"]).to_s,
    question: market["question"].to_s, close_at: parse_time(market["endDate"] || market["endDateIso"]),
    resolved_at: status == "settled" ? parse_time(market["closedTime"]) : nil, status: status,
    metadata: { condition_id: market["conditionId"], slug: market["slug"], market_id: market["id"] }.compact
  }

  def book(msg)
    at = parse_time(msg["timestamp"]) || @clock.call
    sides = [ levels(msg["bids"]), levels(msg["asks"]) ]
    [ BookChange.new(key: [ name, msg["asset_id"] ], at: at, snapshot: true, bids: sides[0], asks: sides[1]),
      top_tick(msg["asset_id"], at, sides, Exchange.number(msg["last_trade_price"])) ]
  end

  def price_change(msg)
    at = parse_time(msg["timestamp"]) || @clock.call
    (msg["price_changes"] || msg["changes"] || []).group_by { |c| c["asset_id"] || msg["asset_id"] }
                                                  .flat_map { |id, items| delta_events(id, at, items) }
  end

  def delta_events(asset_id, at, items)
    sides = items.group_by { |c| c["side"].to_s.upcase }
    change = BookChange.new(**{ key: [ name, asset_id ], at: at, snapshot: false,
                                bids: levels(sides["BUY"]), asks: levels(sides["SELL"]) })
    top = items.reverse_each.find { |c| c["best_bid"] || c["best_ask"] }
    top ? [ change, best_tick(asset_id, at, top) ] : [ change ]
  end

  def best_tick(id, at, data) = Tick.new(**{ key: [ name, id ], at: at, bid: Exchange.number(data["best_bid"]),
                                             ask: Exchange.number(data["best_ask"]) })

  def top_tick(id, at, sides, last)
    bid = sides[0].select { |_, size| size.positive? }.max_by(&:first)
    ask = sides[1].select { |_, size| size.positive? }.min_by(&:first)
    Tick.new(**{ key: [ name, id ], at: at, bid: bid&.first, bid_size: bid&.last,
                 ask: ask&.first, ask_size: ask&.last, last: last })
  end

  def to_print(symbol, trade) = Print.new(**{ key: [ name, symbol ],
                                              at: parse_time(trade["timestamp"] || trade["match_time"]) || @clock.call,
                                              price: Exchange.number(trade["price"]),
                                              size: Exchange.number(trade["size"]),
                                              side: trade["side"].to_s.downcase, trade_id: trade_id(trade) })

  def levels(entries) = (entries || []).map { |e| [ Exchange.number(e["price"]), Exchange.number(e["size"]) ] }
  def parse_list(value) = value.is_a?(String) ? JSON.parse(value) : Array(value)
  def extract_trades(body) = body.is_a?(Hash) ? (body["data"] || body["trades"] || []) : Array(body)

  def trade_id(msg) = (msg.values_at("trade_id", "id", "transactionHash", "transaction_hash").compact.first ||
                       msg.values_at("timestamp", "price", "size").join("-")).to_s

  def next_page_cursor(body, offset, count)
    return body["next_cursor"].presence if body.is_a?(Hash) && body.key?("next_cursor")

    (offset + count).to_s if count >= LIMITS[:trades]
  end

  def parse_time(value)
    return if value.blank?
    return value > 10_000_000_000 ? Exchange.time(value) : Time.at(value).utc if value.is_a?(Integer)

    /\A\d+\z/.match?(value.to_s) ? parse_time(value.to_i) : Exchange.time(value)
  end
end
