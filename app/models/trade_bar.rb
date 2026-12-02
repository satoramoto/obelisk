# One market's trades in one bucket, from TimescaleDB's continuous aggregates (Timescale): open, high,
# low, close, volume, notional (price × size summed, so VWAP is notional / volume), buy and sell
# volume, trades, and large trades (price × size at least Timescale::LARGE). PostgreSQL only.
# Every figure is worked out from the exchanges' own trades; none is read from an exchange.
class TradeBar < ApplicationRecord
  self.abstract_class = true

  belongs_to :market

  # Each bucket size the aggregates keep, and how long they keep it.
  SIZES = { "1s" => "TradeBar::Second", "1m" => "TradeBar::Minute", "1h" => "TradeBar::Hour" }.freeze

  scope :of, ->(markets) { where(market_id: markets.select(:id)) }
  scope :between, ->(from, to) { where(bucket: from...to) }
  scope :chronological, -> { order(:bucket, :market_id) }

  # The model for one bucket size: TradeBar.sized("1m").of(markets)...
  def self.sized(size) = SIZES.fetch(size).constantize

  def vwap = volume.positive? ? notional / volume : nil

  # Buy volume less sell volume, over both: 1 is all buys, −1 all sells.
  def imbalance
    total = buy_volume + sell_volume
    total.positive? ? (buy_volume - sell_volume) / total : nil
  end
end
