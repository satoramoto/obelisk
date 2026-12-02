# A pair's best bid and best ask across its exchanges in one second, and whose each is
# (pair_quotes_1s, Timescale), from the Quotes sampled that second. When the best bid is above the best
# ask the exchanges are crossed: buying on one and selling on the other would have earned `edge_bps`
# before fees. Ours, worked out from each exchange's ticker. PostgreSQL only.
class PairQuote < ApplicationRecord
  self.table_name = "pair_quotes_1s"

  scope :of, ->(pair) { where(base: pair.base, quote: pair.quote) }
  scope :newest_first, -> { order(bucket: :desc) }

  def crossed? = best_bid > best_ask

  # (best bid − best ask) / best ask, in basis points: positive when crossed.
  def edge_bps = (best_bid - best_ask) / best_ask * 10_000
end
