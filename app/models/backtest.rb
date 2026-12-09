# Entry point and strategy registry for the event-driven Ruby backtesting engine (docs/backtesting.md).
module Backtest
  BUILTIN_STRATEGIES = {
    "momentum" => "Backtest::Strategies::Momentum",
    "prediction_threshold" => "Backtest::Strategies::PredictionThreshold"
  }.freeze

  def self.strategies
    built_in = BUILTIN_STRATEGIES.transform_values(&:constantize)
    @custom_strategies ? built_in.merge(@custom_strategies) : built_in
  end

  def self.register(name, klass)
    @custom_strategies ||= {}
    @custom_strategies[name.to_s] = klass
  end

  def self.strategy(name)
    strategies.fetch(name.to_s) do
      raise ArgumentError, "Unknown backtest strategy: #{name.inspect}"
    end
  end

  def self.run(strategy:, market_ids:, **options)
    run_record = BacktestRun.create!(
      strategy: strategy.to_s,
      params: (options[:params] || {}).transform_keys(&:to_s),
      market_ids: Array(market_ids).map(&:to_i),
      from_at: options.fetch(:from_at),
      to_at: options.fetch(:to_at),
      split: (options[:split] || "dev").to_s,
      initial_cash: options[:initial_cash] || BigDecimal("10000")
    )
    execute!(run_record, options)
  end

  def self.execute!(run_record, options = {})
    Backtest::Runner.new(run_record, options).call
  end
end
