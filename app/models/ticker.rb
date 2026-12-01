# A market's ticker: its latest top of book and last trade price, as its exchange last said them.
# One row a market, replaced in place.
class Ticker < ApplicationRecord
  belongs_to :market

  COLUMNS = %i[bid bid_size ask ask_size last volume_24h change_24h].freeze

  # Saves Ticks as each market's ticker, one statement. `ids` maps a Tick's key to its market's id;
  # a Tick for a market we do not know is left out.
  def self.record!(ticks, ids:, now: Time.current)
    rows = ticks.filter_map do |tick|
      next unless (market_id = ids[tick.key])

      tick.to_h.slice(*COLUMNS).merge(market_id: market_id, observed_at: tick.at, created_at: now, updated_at: now)
    end
    upsert_all(rows, unique_by: :market_id, update_only: COLUMNS + %i[observed_at]) if rows.any?
  end

  def mid = bid && ask ? (bid + ask) / 2 : last

  # The spread as basis points of the mid.
  def spread_bps = bid && ask && mid.positive? ? (ask - bid) / mid * 10_000 : nil
end
