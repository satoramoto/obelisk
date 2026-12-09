# Orchestrates replay, broker execution, persistence, and summary computation for a BacktestRun.
class Backtest::Runner
  BATCH = 2_000

  def initialize(run_record, options = {})
    @run = run_record
    @options = options.to_h.transform_keys(&:to_sym)
  end

  def call
    @run.update!(status: "running", started_at: Time.current, error: nil)
    broker = execute_replay
    persist_results(broker)
    complete!(broker)
  rescue StandardError => e
    @run.update!(status: "failed", finished_at: Time.current, error: "#{e.class}: #{e.message}")
    raise
  end

  private

  def execute_replay
    strategy = @options[:strategy_instance] || Backtest.strategy(@run.strategy).new(@run.params)
    broker = build_broker
    context = Backtest::Context.new(broker: broker)
    drive(strategy, broker, context)
    broker
  end

  def drive(strategy, broker, context)
    context.advance_time(@run.from_at)
    strategy.on_start(context)
    broker.snapshot!(@run.from_at)
    build_replay.each { |event| dispatch(event, strategy, broker, context) }
    context.advance_time(@run.to_at)
    strategy.on_finish(context)
    broker.snapshot!(@run.to_at)
  end

  def dispatch(event, strategy, broker, context)
    context.observe(event)
    case event.kind
    when :quote then strategy.on_quote(event, context)
    when :trade then strategy.on_trade(event, context)
    when :resolution
      broker.settle(event.market_id, settlement_price: event.settlement_price, at: event.at)
      strategy.on_resolution(event, context)
    end
    broker.maybe_snapshot!(event.at)
  end

  def build_broker
    markets = Market.where(id: @run.market_ids).index_by(&:id)
    broker_opts = @options.slice(:slippage_bps, :fee_bps, :fees, :equity_interval)
    Backtest::Broker.new(initial_cash: @run.initial_cash, markets: markets, options: broker_opts)
  end

  def build_replay
    replay_opts = @options.slice(:chunk_seconds, :time_shift, :block_shuffle, :seed)
    Backtest::Replay.new(market_ids: @run.market_ids, from_at: @run.from_at, to_at: @run.to_at, options: replay_opts)
  end

  def persist_results(broker)
    persist_trades(broker.trades)
    persist_equity_points(broker.equity_points)
  end

  def persist_trades(trades)
    return if trades.empty?

    now = Time.current
    rows = trades.map { |trade| trade_row(trade, now) }
    rows.each_slice(BATCH) { |slice| BacktestTrade.insert_all(slice) }
  end

  def trade_row(trade, now)
    {
      backtest_run_id: @run.id, market_id: trade.market_id, side: trade.side,
      price: trade.price.to_s("F"), quantity: trade.quantity.to_s("F"),
      fee: trade.fee.to_s("F"), slippage_bps: trade.slippage_bps,
      realized_pnl: trade.realized_pnl&.to_s("F"), executed_at: trade.executed_at,
      created_at: now, updated_at: now
    }
  end

  def persist_equity_points(points)
    return if points.empty?

    now = Time.current
    rows = points.map { |point| equity_row(point, now) }
    rows.each_slice(BATCH) { |slice| BacktestEquityPoint.insert_all(slice) }
  end

  def equity_row(point, now)
    {
      backtest_run_id: @run.id, at: point.at, cash: point.cash.to_s("F"),
      positions_value: point.positions_value.to_s("F"), equity: point.equity.to_s("F"),
      drawdown_pct: point.drawdown_pct, created_at: now, updated_at: now
    }
  end

  def complete!(broker)
    metrics = Backtest::Metrics.compute(
      initial_cash: @run.initial_cash, trades: broker.trades, equity_points: broker.equity_points
    )
    @run.update!(status: "completed", finished_at: Time.current, summary: metrics.to_h)
    @run
  end
end
