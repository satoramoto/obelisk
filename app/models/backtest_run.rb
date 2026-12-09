# One execution of a strategy over historical quotes, trades, and prediction resolutions (docs/backtesting.md).
class BacktestRun < ApplicationRecord
  SPLITS = %w[dev validation holdout walk_forward placebo].freeze
  STATUSES = %w[pending running completed failed].freeze

  has_many :backtest_trades, dependent: :delete_all
  has_many :backtest_equity_points, dependent: :delete_all

  attribute :initial_cash, ExactDecimal.new, default: BigDecimal("10000")

  validates :strategy, :from_at, :to_at, presence: true
  validates :split, inclusion: { in: SPLITS }
  validates :status, inclusion: { in: STATUSES }
  validates :initial_cash, numericality: { greater_than: 0 }
  validate :window_ordered

  scope :recent, -> { order(created_at: :desc, id: :desc) }
  scope :completed, -> { where(status: "completed") }
  scope :for_strategy, ->(name) { where(strategy: name.to_s) }

  private

  def window_ordered
    return unless from_at && to_at && to_at <= from_at

    errors.add(:to_at, "must be after from_at")
  end
end
