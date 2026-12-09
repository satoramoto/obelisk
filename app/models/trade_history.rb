# How far a market's trades have been read, and the reading of the next page (docs/history.md).
# Each exchange implements `trades_page` (forward or backward); every trade goes into `trades`
# (Trade.fill!), complete minutes become minute candles (Candle.fill!), and anything the feeds already
# saved is left as it is. PostgreSQL only for raw trades: SQLite keeps 15 minutes of trades.
class TradeHistory < ApplicationRecord
  RETRY = 60
  LOG_EVERY = 100

  belongs_to :market

  scope :with_market, -> { includes(:market) }
  scope :incomplete, -> { where(completed_at: nil) }
  scope :complete, -> { where.not(completed_at: nil) }
  scope :ordered, -> { with_market.order(:id) }

  def self.configured(path = Rails.root.join("config/history.yml")) = YAML.safe_load_file(path).map { it.split(" ", 2) }

  def self.for_watched! = for!(Watch.symbols_by_exchange.flat_map { |ex, list| list.map { |s| [ ex, s ] } })

  # Each market's row, made when missing, in the order given; the markets are made too.
  def self.for!(keys)
    return [] if keys.empty?

    rows = seed_rows(keys)
    insert_all(rows, unique_by: :market_id)
    ids = rows.map { |row| row[:market_id] }
    with_market.where(market_id: ids).index_by(&:market_id).values_at(*ids)
  end

  def self.seed_rows(keys)
    exchanges = keys.group_by(&:first).map { |name, pairs| Exchange.named(name, pairs.map(&:last)) }
    Market.watch!(exchanges)
    directions = exchanges.to_h { |ex| [ ex.name, ex.try(:history_direction) || "backward" ] }
    ids = Market.ids_by_key
    keys.map { |key| { market_id: ids.fetch(key), direction: directions.fetch(key.first) } }
  end
  private_class_method :seed_rows

  def self.read!(histories, **) = Reader.new(**).read(histories)

  def complete? = completed_at.present?
  def exchange = Exchange.named(market.exchange, [ market.symbol ])

  # Reads one page via `exchange.trades_page`, saves its trades and complete minute candles, and
  # advances the cursor and timestamps. Returns the page's Prints.
  def read_page!(exchange, get:, now: Time.current, build_candles: true)
    page = exchange.trades_page(market.symbol, cursor: cursor || oldest_trade_id&.to_s, direction: direction, get: get)
    prints = page.fetch(:prints)
    filled = Trade.fill!(prints, market_id: market_id, now: now)
    candles = build_candles ? fill_candles!(prints, now: now) : 0
    record_page!(page, filled.saved, candles, now)
    prints
  end

  # Fills trades newer than `newest_traded_at` up to `now` so post-start feed gaps are closed.
  def fill_gap!(exchange, get:, now: Time.current, build_candles: true)
    return 0 unless newest_traded_at && newest_traded_at < now

    span = newest_traded_at..now
    (count, read, saved, max_at, max_id), minutes = read_gap_pages(exchange, span, get, now)
    candles = build_candles && read.positive? ? Candle.fill!(minutes.bars(span), market_id: market_id, now: now) : 0
    update!(newest_traded_at: max_at, newest_trade_id: max_id, **counted(read, saved, candles, count))
    saved
  end

  def failed!(error, now: Time.current)
    update!(pages: pages + 1, last_error: "#{error.class}: #{error.message}", last_error_at: now)
  end

  # How many trade ids from the oldest reached to the newest have no row in `trades`.
  def missing
    return unless oldest_trade_id && newest_trade_id

    saved = Trade.where(market_id: market_id, traded_at: oldest_traded_at..)
                 .where("CAST(trade_id AS bigint) BETWEEN ? AND ?", oldest_trade_id, newest_trade_id).count
    newest_trade_id - oldest_trade_id + 1 - saved
  end

  def to_s
    "#{market.exchange} #{market.symbol} (#{direction}): #{status_label}, #{reach}, " \
      "#{trades_saved} saved of #{trades_read} read (#{candles_added} candles) in #{pages} requests#{error_note}"
  end

  private

  def record_page!(page, saved, candles, now)
    prints = page.fetch(:prints)
    exhausted = page[:exhausted]
    update!(**reached(page, prints), **counted(prints.size, saved, candles),
            source_exhausted: exhausted || source_exhausted?, completed_at: completed_at || (now if exhausted))
  end

  def read_gap_pages(exchange, span, get, now)
    minutes = Backfill::Minutes.new
    tallies = [ 0, 0, 0, newest_traded_at, newest_trade_id ]
    exchange.history(market.symbol, span, get: get).each do |prints|
      filled = Trade.fill!(prints, market_id: market_id, now: now)
      minutes.add(prints)
      tallies = merge_gap(tallies, prints, filled.saved)
    end
    [ tallies, minutes ]
  end

  def merge_gap((count, read, saved, max_at, max_id), prints, added) = [
    count + 1, read + prints.size, saved + added, newest(max_at, prints.map(&:at).max),
    newest(max_id, numeric_ids(prints).max)
  ]

  def fill_candles!(prints, now:)
    return 0 if prints.empty?

    first_at, last_at = prints.map(&:at).minmax
    minutes = Backfill::Minutes.new.tap { |m| m.add(prints) }
    Candle.fill!(minutes.bars(first_at..[ last_at, now ].min), market_id: market_id, now: now)
  end

  def reached(page, prints)
    first_at, last_at = prints.map(&:at).minmax
    min_id, max_id = numeric_ids(prints).minmax
    { cursor: page[:next_cursor] || cursor, newest_cursor: next_newest_cursor(page, prints),
      newest_trade_id: newest(newest_trade_id, max_id), oldest_trade_id: oldest(oldest_trade_id, min_id),
      oldest_traded_at: oldest(oldest_traded_at, first_at), newest_traded_at: newest(newest_traded_at, last_at) }
  end

  def oldest(one, two) = [ one, two ].compact.min
  def newest(one, two) = [ one, two ].compact.max

  def next_newest_cursor(page, prints)
    return page[:next_cursor] || newest_cursor if direction == "forward"

    newest_cursor || prints.max_by(&:at)&.trade_id
  end

  def numeric_ids(prints) = prints.filter_map { |print| Integer(print.trade_id, 10, exception: false) }

  def counted(read, saved, candles, count = 1) = {
    pages: pages + count, trades_read: trades_read + read, trades_saved: trades_saved + saved,
    candles_added: candles_added + candles
  }

  def status_label = complete? ? "complete#{" (exhausted)" if source_exhausted?}" : "reading"

  def reach
    return "up to #{newest_traded_at.utc.iso8601} (cursor #{cursor})" if direction == "forward" && newest_traded_at
    return "not started" unless oldest_traded_at

    "back to #{oldest_traded_at.utc.iso8601} (#{oldest_trade_id ? "id #{oldest_trade_id}" : "cursor #{cursor}"})"
  end

  def error_note = last_error && ", last error #{last_error_at.utc.iso8601}: #{last_error}"
end
