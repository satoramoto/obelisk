# How far back a market's trades have been read, and the reading of the next page (docs/history.md).
# Each market is read from its newest trade back to its first, a page at a time, by the exchange's own
# trade ids: every trade goes into `trades` (Trade.fill!), and one the feeds already saved is left as
# it is. bin/history reads the markets config/history.yml names, in order (TradeHistory::Reader); a
# restart picks up from the oldest id reached. PostgreSQL only: SQLite keeps 15 minutes of trades.
class TradeHistory < ApplicationRecord
  # How long a page that failed after its tries waits before it is asked for again: the reading is
  # meant to run for days, through an exchange's bad minutes.
  RETRY = 60
  # Every how many pages a market's progress is logged.
  LOG_EVERY = 100

  belongs_to :market

  scope :with_market, -> { includes(:market) }

  # The markets config/history.yml names, in the order they are read: [[exchange, symbol], ...].
  def self.configured(path = Rails.root.join("config/history.yml"))
    YAML.safe_load_file(path).map { |line| line.split(" ", 2) }
  end

  # Each market's row, made when missing, in the order given; the markets are made too.
  def self.for!(keys)
    keys.group_by(&:first).each { |name, pairs| Market.watch!([ Exchange.named(name, pairs.map(&:last)) ]) }
    market_ids = Market.ids_by_key.values_at(*keys)
    insert_all(market_ids.map { |id| { market_id: id } }, unique_by: :market_id)
    with_market.where(market_id: market_ids).index_by(&:market_id).values_at(*market_ids)
  end

  # Reads `histories` back to their first trades (TradeHistory::Reader).
  def self.read!(histories, **) = Reader.new(**).read(histories)

  def complete? = completed_at.present?

  def exchange = Exchange.named(market.exchange, [ market.symbol ])

  # Reads the page just older than the oldest trade reached, saves its trades, and moves back past
  # them. A page shorter than the exchange's most holds the market's first trade. Returns the page.
  def read_page!(exchange, get:, now: Time.current)
    prints = exchange.trades_before(market.symbol, oldest_trade_id, get: get)
    filled = Trade.fill!(prints, market_id: market_id, now: now)
    first = prints.size < exchange.class::TRADES_PAGE
    update!(**reached(prints), **counted(prints, filled), completed_at: (now if first))
    prints
  end

  # A page that failed after its tries (History.attempt): counted, and kept with its time until the
  # next failure, so the status says what last went wrong and when.
  def failed!(error, now: Time.current)
    update!(pages: pages + 1, last_error: "#{error.class}: #{error.message}", last_error_at: now)
  end

  # How many trade ids from the oldest reached to the newest have no row in `trades`. Coinbase numbers
  # a product's trades without a gap, so none missing is the whole history, exactly. Ours, worked out
  # from the trades saved; it counts every row in the span, so it is slow on a long one.
  def missing
    return unless oldest_trade_id && newest_trade_id

    saved = Trade.where(market_id: market_id, traded_at: oldest_traded_at..)
                 .where("CAST(trade_id AS bigint) BETWEEN ? AND ?", oldest_trade_id, newest_trade_id).count
    newest_trade_id - oldest_trade_id + 1 - saved
  end

  # One line for `bin/rails history:status` and bin/history's log.
  def to_s
    "#{market.exchange} #{market.symbol}: #{complete? ? "complete" : "reading"}, #{reach}, " \
      "#{trades_saved} saved of #{trades_read} read in #{pages} requests#{error_note}"
  end

  private

  # Where a page leaves the reading: the oldest trade on it, and the newest the reading started from.
  def reached(prints)
    ids = prints.map { |print| Integer(print.trade_id) }
    oldest = prints.min_by { |print| Integer(print.trade_id) }
    { newest_trade_id: newest_trade_id || ids.max, oldest_trade_id: ids.min || oldest_trade_id,
      oldest_traded_at: oldest&.at || oldest_traded_at }
  end

  def counted(prints, filled)
    { pages: pages + 1, trades_read: trades_read + prints.size, trades_saved: trades_saved + filled.saved }
  end

  def reach = oldest_traded_at ? "back to #{oldest_traded_at.utc.iso8601} (id #{oldest_trade_id})" : "not started"

  def error_note = last_error && ", last error #{last_error_at.utc.iso8601}: #{last_error}"
end
