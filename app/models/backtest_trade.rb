# One simulated fill or binary settlement recorded during a BacktestRun (docs/backtesting.md).
class BacktestTrade < ApplicationRecord
  SIDES = %w[buy sell settle].freeze

  belongs_to :backtest_run
  belongs_to :market

  attribute :price, ExactDecimal.new
  attribute :quantity, ExactDecimal.new
  attribute :fee, ExactDecimal.new, default: BigDecimal("0")
  attribute :realized_pnl, ExactDecimal.new

  validates :side, inclusion: { in: SIDES }
  validates :executed_at, presence: true
  validates :price, numericality: { greater_than_or_equal_to: 0 }
  validates :quantity, numericality: { greater_than: 0 }
  validates :fee, numericality: { greater_than_or_equal_to: 0 }

  scope :chronological, -> { order(:executed_at, :id) }
end
