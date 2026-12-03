# One deposit to or withdrawal from one of Satoshi's exchange accounts, as the exchange reported it
# (docs/cost-basis.md). Kept now so the history is whole; CostBasis does not read transfers yet: moving
# lots between exchanges, matched by tx_hash, is the next step.
class Transfer < ApplicationRecord
  DIRECTIONS = %w[in out].freeze

  attribute :quantity, ExactDecimal.new
  attribute :fee, ExactDecimal.new, default: 0

  validates :venue, inclusion: { in: Exchange::NAMES }
  validates :direction, inclusion: { in: DIRECTIONS }
  validates :transfer_id, :asset, :transferred_at, presence: true
  validates :quantity, numericality: { greater_than: 0 }

  scope :chronological, -> { order(:transferred_at, :id) }
end
