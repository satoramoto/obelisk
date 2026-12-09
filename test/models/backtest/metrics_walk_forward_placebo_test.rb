require "test_helper"

class Backtest::MetricsWalkForwardPlaceboTest < ActiveSupport::TestCase
  setup do
    @t0 = Time.utc(2026, 12, 1, 0, 0, 0)
    @market = Market.create!(exchange: "coinbase", symbol: "BTC-USD", base: "BTC", quote: "USD")
  end

  test "computes exact metrics including sharpe, drawdown, hit rate, and profit factor" do
    trades = [
      fill("buy", price: "100", pnl: nil, at: @t0),
      fill("sell", price: "120", pnl: "18", at: @t0 + 3600),
      fill("buy", price: "120", pnl: nil, at: @t0 + 7200),
      fill("sell", price: "114", pnl: "-8", at: @t0 + 10_800)
    ]
    points = [
      point(@t0, "1000", 0.0),
      point(@t0 + 3600, "1018", 0.0),
      point(@t0 + 7200, "1015", 0.294695),
      point(@t0 + 10_800, "1010", 0.785855)
    ]

    metrics = Backtest::Metrics.compute(initial_cash: BigDecimal("1000"), trades: trades, equity_points: points)

    assert_equal BigDecimal("10"), metrics.net_pnl
    assert_in_delta 1.0, metrics.total_return_pct, 1e-6
    assert_in_delta 0.5, metrics.hit_rate, 1e-6
    assert_in_delta 2.25, metrics.profit_factor, 1e-6
    assert_equal 4, metrics.trades_count
    assert_equal 1, metrics.winning_trades
    assert_equal 1, metrics.losing_trades
    assert_equal BigDecimal("4"), metrics.total_fees
    assert_in_delta 0.785855, metrics.max_drawdown_pct, 1e-6
    assert_operator metrics.sharpe, :>, 0.0
  end

  test "walk_forward three_way splits cleanly into dev, validation, and holdout with embargo" do
    seed_series(60)
    result = Backtest::WalkForward.three_way(
      strategy: "momentum",
      market_ids: [ @market.id ],
      from_at: @t0,
      to_at: @t0 + 3600,
      embargo_seconds: 60,
      params: { lookback: 2, entry_return_pct: 0.5, exit_return_pct: -0.5 }
    )

    assert_equal %w[dev validation holdout], [ result.dev.split, result.validation.split, result.holdout.split ]
    assert_equal 60, (result.validation.from_at - result.dev.to_at).to_i
    assert_equal 60, (result.holdout.from_at - result.validation.to_at).to_i
    statuses = [ result.dev.status, result.validation.status, result.holdout.status ]
    assert_equal %w[completed completed completed], statuses
  end

  test "walk_forward rolling evaluates sequential train/test windows" do
    seed_series(60)
    result = Backtest::WalkForward.rolling(
      strategy: "momentum",
      market_ids: [ @market.id ],
      from_at: @t0,
      to_at: @t0 + 3600,
      train_seconds: 1200,
      test_seconds: 600,
      embargo_seconds: 60
    )

    assert_equal 3, result.windows.size
    assert(result.windows.all? { |win| win.run.split == "walk_forward" && win.run.status == "completed" })
    assert_equal 60, (result.windows.first.test_from - result.windows.first.train_to).to_i
  end

  test "placebo compares real run against block_shuffle and time_shift null distributions" do
    seed_series(30)
    shuffled = Backtest::Placebo.run(
      strategy: "momentum",
      market_ids: [ @market.id ],
      from_at: @t0,
      to_at: @t0 + 1800,
      iterations: 4,
      mode: :block_shuffle,
      block_seconds: 180,
      seed: 11,
      params: { lookback: 2, entry_return_pct: 0.5, exit_return_pct: -0.5 }
    )
    shifted = Backtest::Placebo.run(
      strategy: "momentum",
      market_ids: [ @market.id ],
      from_at: @t0,
      to_at: @t0 + 1800,
      iterations: 3,
      mode: :time_shift,
      real_run: shuffled.real_run
    )

    assert_equal 4, shuffled.placebo_runs.size
    assert(shuffled.placebo_runs.all? { |run| run.split == "placebo" && run.status == "completed" })
    assert_includes [ true, false ], shuffled.beats_placebo
    assert_operator shuffled.return_p_value, :>, 0.0
    assert_operator shuffled.return_p_value, :<=, 1.0
    assert_equal 3, shifted.placebo_runs.size
  end

  private

  def seed_series(count)
    count.times do |i|
      price = 100.0 + (Math.sin(i / 4.0) * 5.0) + (i * 0.2)
      Trade.create!(market: @market, trade_id: "wf-#{i}", side: "buy", price: price, size: 1, traded_at: @t0 + (i * 60))
    end
  end

  def fill(side, price:, pnl:, at:)
    Backtest::Broker::FillRecord.new(
      @market.id, side, BigDecimal(price), BigDecimal("1"), BigDecimal("1"), 0.0, pnl && BigDecimal(pnl), at
    )
  end

  def point(at, equity, drawdown)
    Backtest::Broker::EquityPointRecord.new(at, BigDecimal(equity), BigDecimal("0"), BigDecimal(equity), drawdown)
  end
end
