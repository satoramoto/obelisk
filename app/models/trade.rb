# One trade on a market, as its exchange sent it (a Print, docs/feeds.md): the tape the Desk's Recent
# Trades shows and the signals are built from. On SQLite only the last KEEP of them are kept; on
# PostgreSQL trades is a hypertable that keeps Timescale::RAW_RETENTION of them (docs/timescale.md).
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

  # Forgets trades older than KEEP, on SQLite; Timescale's retention policy drops them on PostgreSQL.
  def self.prune!(now = Time.current)
    where(traded_at: ...(now - KEEP)).delete_all unless Timescale.enabled?
  end
end
