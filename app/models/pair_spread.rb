# One minute of a pair's cross-exchange spread (pair_spreads_1m, Timescale): of the seconds two or more
# of its exchanges were quoted, how many were crossed (one's best bid above another's best ask), and
# the widest and mean edge in basis points before fees. Ours, from PairQuote. PostgreSQL only.
class PairSpread < ApplicationRecord
  self.table_name = "pair_spreads_1m"

  scope :of, ->(pair) { where(base: pair.base, quote: pair.quote) }
  scope :between, ->(from, to) { where(bucket: from...to) }
  scope :chronological, -> { order(:bucket) }
end
