# One market's top of book in one second, as its exchange's ticker last said it (Tick): the Tape samples
# every connected market once a second, so a pair's exchanges can be set side by side second by second
# (PairQuote, PairSpread). `observed_at` is when the exchange said it. On SQLite only the last KEEP are
# kept; on PostgreSQL quotes is a hypertable that keeps Timescale::RAW_RETENTION (docs/timescale.md).
class Quote < ApplicationRecord
  KEEP = 15.minutes
  COLUMNS = %i[observed_at bid bid_size ask ask_size].freeze

  belongs_to :market

  # Saves the Ticks sampled at `sampled_at`, one statement; a market sampled twice in one second keeps the
  # later. A Tick without both a bid and an ask is left out.
  def self.record!(ticks, sampled_at:, ids:)
    second = Time.at(sampled_at.to_i).utc
    rows = ticks.filter_map do |tick|
      next unless (market_id = ids[tick.key]) && tick.bid && tick.ask

      { market_id: market_id, sampled_at: second, observed_at: tick.at, bid: tick.bid, bid_size: tick.bid_size,
        ask: tick.ask, ask_size: tick.ask_size }
    end
    upsert_all(rows, unique_by: %i[market_id sampled_at], update_only: COLUMNS, returning: false) if rows.any?
  end

  # Forgets quotes older than KEEP, on SQLite; Timescale's retention policy drops them on PostgreSQL.
  def self.prune!(now = Time.current)
    where(sampled_at: ...(now - KEEP)).delete_all unless Timescale.enabled?
  end
end
