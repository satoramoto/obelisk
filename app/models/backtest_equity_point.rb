# One mark-to-market equity snapshot recorded during a BacktestRun (docs/backtesting.md).
class BacktestEquityPoint < ApplicationRecord
  belongs_to :backtest_run

  attribute :cash, ExactDecimal.new
  attribute :positions_value, ExactDecimal.new
  attribute :equity, ExactDecimal.new

  validates :at, :cash, :positions_value, :equity, presence: true

  scope :chronological, -> { order(:at, :id) }
end
