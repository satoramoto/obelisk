require "test_helper"

class Backtest::EngineTest < ActiveSupport::TestCase
  class NoLookAheadSpy < Backtest::Strategy
    attr_reader :violations

    def initialize(params = {})
      super
      @violations = []
    end

    def on_quote(quote, context)
      check_point_in_time(quote, context)
    end

    def on_trade(trade, context)
      check_point_in_time(trade, context)
    end

    private

    def check_point_in_time(event, context)
      @violations << "now mismatch" unless context.now == event.at
      lq = context.latest_quote(event.market_id)
      lt = context.latest_trade(event.market_id)
      @violations << "future quote" if lq && lq.at > context.now
      @violations << "future trade" if lt && lt.at > context.now
    end
  end

  class ExplodingStrategy < Backtest::Strategy
    def on_start(_context)
      raise "boom"
    end
  end

  setup do
    @t0 = Time.utc(2026, 12, 1, 0, 0, 0)
    @market = Market.create!(exchange: "coinbase", symbol: "BTC-USD", base: "BTC", quote: "USD")
  end

  test "runs momentum strategy end-to-end and persists trades, equity curve, and summary" do
    prices = [ 100, 100.2, 100.5, 101.0, 102.0, 103.0, 101.0, 99.0, 98.0 ]
    prices.each_with_index do |price, idx|
      Trade.create!(
        market: @market, trade_id: "m-#{idx}", side: "buy", price: price, size: 1, traded_at: @t0 + (idx * 60)
      )
    end

    run = Backtest.run(
      strategy: "momentum",
      market_ids: [ @market.id ],
      from_at: @t0,
      to_at: @t0 + 600,
      params: { lookback: 3, entry_return_pct: 1.0, exit_return_pct: -1.0, order_size: 2 },
      initial_cash: BigDecimal("1000"),
      equity_interval: :per_trade
    )

    assert_equal "completed", run.status
    assert_equal 2, run.backtest_trades.count
    assert_equal %w[buy sell], run.backtest_trades.chronological.pluck(:side)
    assert_operator run.backtest_equity_points.count, :>=, 2
    assert_equal 2, run.summary["trades_count"]
  end

  test "prediction threshold strategy buys below threshold and settles at binary resolution" do
    pred = Market.create!(
      exchange: "polymarket", symbol: "BTC-100K-YES", base: "BTC-100K", quote: "USDC", asset_class: "prediction"
    )
    Quote.create!(market: pred, sampled_at: @t0 + 60, observed_at: @t0 + 60, bid: 0.34, ask: 0.35)
    Quote.create!(market: pred, sampled_at: @t0 + 120, observed_at: @t0 + 120, bid: 0.60, ask: 0.62)
    insert_contract(pred.id, @t0 + 180, "1")

    run = Backtest.run(
      strategy: "prediction_threshold",
      market_ids: [ pred.id ],
      from_at: @t0,
      to_at: @t0 + 240,
      params: { buy_below: 0.40, take_profit_above: nil, order_size: 100 },
      initial_cash: BigDecimal("1000")
    )

    trades = run.backtest_trades.chronological.to_a
    assert_equal %w[buy settle], trades.map(&:side)
    assert_equal BigDecimal("65"), trades.last.realized_pnl
    assert_equal BigDecimal("1065"), BigDecimal(run.summary["final_equity"])
  end

  test "strategy context enforces strict point-in-time isolation with zero look-ahead" do
    3.times do |i|
      at = @t0 + (i * 60)
      Quote.create!(market: @market, sampled_at: at, observed_at: at, bid: 100 + i, ask: 101 + i)
      Trade.create!(market: @market, trade_id: "p-#{i}", side: "buy", price: 100.5 + i, size: 1, traded_at: at)
    end
    spy = NoLookAheadSpy.new

    run = Backtest.run(
      strategy: "spy", market_ids: [ @market.id ], from_at: @t0, to_at: @t0 + 180, strategy_instance: spy
    )

    assert_equal "completed", run.status
    assert_empty spy.violations
  end

  test "records failed status and error message when strategy raises" do
    run = BacktestRun.create!(strategy: "exploding", from_at: @t0, to_at: @t0 + 60, market_ids: [ @market.id ])

    assert_raises(RuntimeError) do
      Backtest.execute!(run, strategy_instance: ExplodingStrategy.new)
    end
    run.reload
    assert_equal "failed", run.status
    assert_includes run.error, "RuntimeError: boom"
    assert_not_nil run.finished_at
  end

  private

  def insert_contract(market_id, resolved_at, settlement_price)
    now = Time.current
    stmt = "INSERT INTO prediction_contracts " \
           "(exchange, symbol, market_id, event_id, question, outcome, resolved_at, status, settlement_price, " \
           "metadata, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"
    sql = ActiveRecord::Base.sanitize_sql_array(
      [ stmt, "polymarket", "BTC-100K-YES", market_id, "evt-btc", "BTC above 100k?", "YES",
        resolved_at, "resolved", settlement_price, "{}", now, now ]
    )
    ActiveRecord::Base.connection.execute(sql)
  end
end
