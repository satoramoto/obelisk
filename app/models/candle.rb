# A market's price over one interval (a minute today), built from its exchange's trades. This is the
# price history the analytics read (PriceHistory).
class Candle < ApplicationRecord
  belongs_to :market

  COLUMNS = %i[open high low close volume trades bid_close ask_close].freeze

  scope :minutes, -> { where(interval: 60) }
  scope :between, ->(from, to) { where(opened_at: from...to) }
  scope :of, ->(markets) { where(market_id: markets.select(:id)) }
  scope :chronological, -> { order(:opened_at) }

  # Only the final minute of each UTC bucket. The close is observed at opened_at + 60 seconds.
  scope :at_closes, lambda { |seconds|
    epoch = if connection.adapter_name == "PostgreSQL"
              "CAST(EXTRACT(EPOCH FROM opened_at) AS bigint)"
            else
              "CAST(strftime('%s', opened_at) AS integer)"
            end
    where("(#{epoch} + 60) % ? = 0", seconds)
  }

  # When the newest minute candle of any market opened: the last time the feeds or a backfill saved one.
  def self.last_minute = minutes.maximum(:opened_at)

  # Saves one market's minutes read from an exchange's history (Backfill::Minutes#bars), but a minute
  # that already has a candle keeps it: the feeds' has the top of book too. How many were added.
  def self.fill!(rows, market_id:, now: Time.current)
    rows = rows.map { |row| row.merge(market_id: market_id, interval: 60, created_at: now, updated_at: now) }
    rows.each_slice(Trade::BATCH).sum do |slice|
      insert_all(slice, unique_by: %i[market_id interval opened_at]).length
    end
  end

  # Saves Bars, one statement. A bar written again (it is still open, or a late trade reached it
  # inside the grace) replaces what was there: the Bar holds the whole interval.
  def self.record!(bars, ids:, now: Time.current)
    rows = bars.filter_map do |bar|
      next unless (market_id = ids[bar.key])

      figures = COLUMNS.index_with { |column| bar.public_send(column) }
      figures.merge(market_id: market_id, interval: bar.interval, opened_at: bar.opened_at, created_at: now,
                    updated_at: now)
    end
    upsert_all(rows, unique_by: %i[market_id interval opened_at], update_only: COLUMNS) if rows.any?
  end
end
