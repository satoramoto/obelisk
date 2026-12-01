# One trade on a market, as its exchange sent it (a Print, docs/feeds.md): the recent tape the Desk's
# Recent Trades shows. Only the last KEEP of them are kept; the price history is the candles.
class Trade < ApplicationRecord
  KEEP = 15.minutes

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
    rows = rows.index_by { |row| row.values_at(:market_id, :trade_id) }.values
    upsert_all(rows, unique_by: %i[market_id trade_id], update_only: %i[price size]) if rows.any?
  end

  # Forgets trades older than KEEP.
  def self.prune!(now = Time.current) = where(traded_at: ...(now - KEEP)).delete_all
end
