# Summary performance metrics computed from a backtest's trades and equity curve (docs/backtesting.md).
class Backtest::Metrics
  ZERO = BigDecimal("0")
  SECONDS_PER_YEAR = 365.25 * 86_400.0

  Result = Data.define(
    :net_pnl, :total_return_pct, :sharpe, :max_drawdown_pct, :hit_rate,
    :profit_factor, :trades_count, :winning_trades, :losing_trades, :total_fees, :final_equity
  ) do
    def to_h
      {
        "net_pnl" => net_pnl.to_s("F"),
        "total_return_pct" => total_return_pct,
        "sharpe" => sharpe,
        "max_drawdown_pct" => max_drawdown_pct,
        "hit_rate" => hit_rate,
        "profit_factor" => profit_factor,
        "trades_count" => trades_count,
        "winning_trades" => winning_trades,
        "losing_trades" => losing_trades,
        "total_fees" => total_fees.to_s("F"),
        "final_equity" => final_equity.to_s("F")
      }
    end
  end

  def self.compute(initial_cash:, trades:, equity_points:)
    new(initial_cash: initial_cash, trades: trades, equity_points: equity_points).compute
  end

  def initialize(initial_cash:, trades:, equity_points:)
    @initial_cash = BigDecimal(initial_cash.to_s)
    @trades = trades
    @equity_points = equity_points
  end

  def compute
    stats = closed_trade_stats
    Result.new(
      net_pnl: net_pnl, total_return_pct: total_return_pct, sharpe: annualized_sharpe,
      max_drawdown_pct: max_drawdown_pct, trades_count: @trades.size,
      total_fees: total_fees, final_equity: final_equity, **stats
    )
  end

  private

  def closed_trade_stats
    closed = @trades.reject { |trade| trade.realized_pnl.nil? }
    wins = closed.select { |trade| trade.realized_pnl.positive? }
    losing = closed.select { |trade| trade.realized_pnl.negative? }
    {
      hit_rate: hit_rate(wins.size, closed.size),
      profit_factor: profit_factor(wins, losing),
      winning_trades: wins.size,
      losing_trades: losing.size
    }
  end

  def final_equity = @equity_points.last&.equity || @initial_cash
  def net_pnl = final_equity - @initial_cash
  def total_fees = @trades.sum(ZERO, &:fee)
  def max_drawdown_pct = (@equity_points.map(&:drawdown_pct).max || 0.0).round(6)

  def total_return_pct
    return 0.0 unless @initial_cash.positive?

    (net_pnl / @initial_cash * 100).to_f.round(6)
  end

  def hit_rate(wins, total)
    total.positive? ? (wins.to_f / total).round(6) : 0.0
  end

  def profit_factor(wins, losing)
    gross_profit = wins.sum(ZERO, &:realized_pnl)
    gross_loss = losing.sum(ZERO, &:realized_pnl).abs
    return 0.0 if gross_profit.zero?
    return nil if gross_loss.zero?

    (gross_profit / gross_loss).to_f.round(6)
  end

  def annualized_sharpe
    returns = period_returns
    return 0.0 if returns.size < 2

    mean, std = mean_and_std(returns)
    scale = annualization_factor(returns.size)
    std.positive? && scale.positive? ? (mean / std * scale).round(6) : 0.0
  end

  def annualization_factor(count)
    span = (@equity_points.last.at - @equity_points.first.at).to_f
    return 0.0 unless span.positive?

    Math.sqrt(SECONDS_PER_YEAR / (span / count))
  end

  def period_returns
    @equity_points.each_cons(2).filter_map do |prev, curr|
      next unless prev.equity.positive?

      ((curr.equity - prev.equity) / prev.equity).to_f
    end
  end

  def mean_and_std(values)
    mean = values.sum / values.size.to_f
    variance = values.sum { |val| (val - mean)**2 } / (values.size - 1).to_f
    [ mean, Math.sqrt(variance) ]
  end
end
