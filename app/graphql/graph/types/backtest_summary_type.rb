module Graph
  module Types
    class BacktestSummaryType < BaseObject
      description "Aggregate performance metrics computed by Obelisk for a completed backtest run."

      field :net_pnl, DecimalType, "Net profit or loss after fees, in quote currency.", null: true
      field :total_return_pct, Float, "Total percentage return on initial cash, in percent.", null: true
      field :sharpe, Float, "Annualized Sharpe ratio of equity curve returns, dimensionless.", null: true
      field :max_drawdown_pct, Float, "Peak-to-trough maximum equity drawdown, in percent.", null: true
      field :hit_rate, Float, "Fraction of closed trades with positive realized PnL, from 0 to 1.", null: true
      field :profit_factor, Float, "Gross profit divided by gross loss across closed trades, dimensionless.", null: true
      field :trades_count, Integer, "Total number of simulated fills and settlements, count.", null: true
      field :winning_trades, Integer, "Number of closed trades with positive realized PnL, count.", null: true
      field :losing_trades, Integer, "Number of closed trades with negative realized PnL, count.", null: true
      field :total_fees, DecimalType, "Cumulative simulated venue fees paid, in quote currency.", null: true
      field :final_equity, DecimalType, "Ending cash plus positions value, in quote currency.", null: true

      def net_pnl = decimal_field("net_pnl")
      def total_return_pct = object["total_return_pct"]
      def sharpe = object["sharpe"]
      def max_drawdown_pct = object["max_drawdown_pct"]
      def hit_rate = object["hit_rate"]
      def profit_factor = object["profit_factor"]
      def trades_count = object["trades_count"]
      def winning_trades = object["winning_trades"]
      def losing_trades = object["losing_trades"]
      def total_fees = decimal_field("total_fees")
      def final_equity = decimal_field("final_equity")

      private

      def decimal_field(key)
        value = object[key]
        value.nil? ? nil : BigDecimal(value.to_s)
      end
    end
  end
end
