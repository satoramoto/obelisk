require "test_helper"

class BacktestRunTest < ActiveSupport::TestCase
  setup do
    @t0 = Time.utc(2026, 12, 1, 0, 0, 0)
    @t1 = Time.utc(2026, 12, 2, 0, 0, 0)
    @market = Market.create!(exchange: "coinbase", symbol: "BTC-USD", base: "BTC", quote: "USD")
  end

  test "validates required attributes, splits, statuses, and window ordering" do
    run = BacktestRun.new(strategy: "momentum", from_at: @t0, to_at: @t1, split: "dev", status: "pending")
    assert_predicate run, :valid?

    assert_not BacktestRun.new(strategy: "momentum", from_at: @t1, to_at: @t0).valid?
    assert_not BacktestRun.new(strategy: "momentum", from_at: @t0, to_at: @t1, split: "bogus").valid?
    assert_not BacktestRun.new(strategy: "momentum", from_at: @t0, to_at: @t1, status: "bogus").valid?
    assert_not BacktestRun.new(strategy: "momentum", from_at: @t0, to_at: @t1, initial_cash: 0).valid?
  end

  test "scopes filter recent, completed, and by strategy" do
    r1 = BacktestRun.create!(strategy: "momentum", from_at: @t0, to_at: @t1, status: "completed")
    r2 = BacktestRun.create!(strategy: "prediction_threshold", from_at: @t0, to_at: @t1, status: "failed")
    r3 = BacktestRun.create!(strategy: "momentum", from_at: @t0, to_at: @t1, status: "completed")

    assert_equal [ r3.id, r2.id, r1.id ], BacktestRun.recent.pluck(:id)
    assert_equal [ r1.id, r3.id ], BacktestRun.completed.order(:id).pluck(:id)
    assert_equal [ r1.id, r3.id ], BacktestRun.for_strategy("momentum").order(:id).pluck(:id)
  end

  test "backtest trades and equity points preserve exact decimal precision and chronological order" do
    run = BacktestRun.create!(strategy: "momentum", from_at: @t0, to_at: @t1, initial_cash: "10000.123456789012345678")
    t_late = BacktestTrade.create!(
      backtest_run: run, market: @market, side: "sell", price: "100.123456789012345678",
      quantity: "0.123456789012345678", fee: "0.000000000000000001", realized_pnl: "1.234567890123456789",
      executed_at: @t0 + 60
    )
    t_early = BacktestTrade.create!(
      backtest_run: run, market: @market, side: "buy", price: "90.0",
      quantity: "0.123456789012345678", executed_at: @t0 + 10
    )

    assert_equal BigDecimal("10000.123456789012345678"), run.reload.initial_cash
    assert_equal [ t_early.id, t_late.id ], run.backtest_trades.chronological.pluck(:id)
    assert_equal BigDecimal("100.123456789012345678"), t_late.reload.price
    assert_equal BigDecimal("1.234567890123456789"), t_late.realized_pnl
  end

  test "destroying a run deletes its trades and equity points" do
    run = BacktestRun.create!(strategy: "momentum", from_at: @t0, to_at: @t1)
    BacktestTrade.create!(
      backtest_run: run, market: @market, side: "buy", price: "100", quantity: "1", executed_at: @t0
    )
    BacktestEquityPoint.create!(backtest_run: run, at: @t0, cash: "9900", positions_value: "100", equity: "10000")

    run.destroy!
    assert_equal 0, BacktestTrade.where(backtest_run_id: run.id).count
    assert_equal 0, BacktestEquityPoint.where(backtest_run_id: run.id).count
  end

  test "graphql backtest types expose documented fields" do
    types = [
      Graph::Types::BacktestRunType,
      Graph::Types::BacktestTradeType,
      Graph::Types::BacktestEquityPointType,
      Graph::Types::BacktestSummaryType
    ]
    types.each do |type|
      type.fields.each_value do |field|
        assert_predicate field.description, :present?, "#{type.graphql_name}.#{field.name} missing description"
      end
    end
  end
end
