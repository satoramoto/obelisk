# One trade on a market, as its exchange sent it (a Print, docs/feeds.md): the tape the Desk's Recent
# Trades shows and the signals are built from. On SQLite only the last KEEP of them are kept; on
# PostgreSQL trades is a hypertable that keeps every one, and TradeHistory reads each market's back to
# its first (docs/timescale.md, docs/history.md).
class Trade < ApplicationRecord
  KEEP = 15.minutes

  # On PostgreSQL the table has no primary key (a hypertable's must name traded_at); id still counts up.
  self.primary_key = :id

  belongs_to :market

  scope :of, ->(markets) { where(market_id: markets.select(:id)) }
  scope :newest_first, -> { order(traded_at: :desc, id: :desc) }
  # The newest `count` trades of `markets`, each with its market: one statement for the trades, one for markets.
  scope :recent, ->(markets, count) { of(markets).newest_first.includes(:market).limit(count) }

  # Saves Prints, one statement; a trade the exchange sent twice is kept once, as last sent. `ids` maps a Print's key
  # to its market's id; a Print for a market we do not know is left out.
  def self.record!(prints, ids:, now: Time.current)
    rows = prints.filter_map do |print|
      next unless (market_id = ids[print.key])

      { market_id: market_id, trade_id: print.trade_id.to_s, side: print.side, price: print.price, size: print.size,
        traded_at: print.at, created_at: now }
    end
    # Postgres refuses one statement that upserts a row twice, so a trade sent twice in one second is kept as last sent.
    rows = rows.index_by { |row| row.values_at(:market_id, :trade_id, :traded_at) }.values
    upsert_all(rows, unique_by: %i[market_id trade_id traded_at], update_only: %i[price size]) if rows.any?
  end

  # What fill! did with a page of trades.
  Filled = Data.define(:saved, :known, :same_side)
  BATCH = 5_000

  # Saves trades read from an exchange's history (Backfill) for one market, leaving every trade already
  # saved, by the feeds or a backfill before, as it is. Which are already saved is read by trade id
  # within a second of the page, so a time the REST and the WebSocket give a little differently is not
  # a second row. `same_side` counts the saved ones whose side the page gives too.
  def self.fill!(prints, market_id:, now: Time.current)
    saved = sides_saved(prints, market_id)
    fresh = prints.reject { |print| saved.key?(print.trade_id) }.uniq(&:trade_id)
    same_side = prints.count { |print| saved[print.trade_id] == print.side }
    Filled.new(insert_new(fresh, market_id, now), prints.size - fresh.size, same_side)
  end

  # { trade_id => side } of the Prints already saved for the market.
  def self.sides_saved(prints, market_id)
    return {} if prints.empty?

    first, last = prints.map(&:at).minmax
    where(market_id: market_id, trade_id: prints.map(&:trade_id), traded_at: (first - 1)..(last + 1))
      .pluck(:trade_id, :side).to_h
  end

  def self.insert_new(prints, market_id, now)
    rows = prints.map do |print|
      { market_id: market_id, trade_id: print.trade_id, side: print.side, price: print.price, size: print.size,
        traded_at: print.at, created_at: now }
    end
    # Returning trade_id, not id: on PostgreSQL the hypertable has no primary key for Rails to return.
    rows.each_slice(BATCH).sum do |slice|
      insert_all(slice, unique_by: %i[market_id trade_id traded_at], returning: %i[trade_id]).length
    end
  end
  private_class_method :sides_saved, :insert_new

  # Forgets trades older than KEEP, on SQLite; Timescale's retention policy drops them on PostgreSQL.
  def self.prune!(now = Time.current)
    where(traded_at: ...(now - KEEP)).delete_all unless Timescale.enabled?
  end
end
