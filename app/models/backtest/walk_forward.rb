# Walk-forward and 3-way time split evaluation following ARCHITECTURE.md's honest backtesting protocol.
class Backtest::WalkForward
  DEFAULT_RATIOS = [ 0.6, 0.2, 0.2 ].freeze

  ThreeWayResult = Data.define(:dev, :validation, :holdout)
  WindowResult = Data.define(:train_from, :train_to, :test_from, :test_to, :run)
  RollingResult = Data.define(:windows, :mean_return_pct, :mean_sharpe, :total_trades)

  def self.three_way(strategy:, market_ids:, **options)
    new(strategy: strategy, market_ids: market_ids, options: options).three_way
  end

  def self.rolling(strategy:, market_ids:, **options)
    new(strategy: strategy, market_ids: market_ids, options: options).rolling
  end

  def initialize(strategy:, market_ids:, options: {})
    @strategy = strategy
    @market_ids = market_ids
    @options = options.to_h.transform_keys(&:to_sym)
    @from_at = @options.fetch(:from_at)
    @to_at = @options.fetch(:to_at)
    @embargo = (@options[:embargo_seconds] || 0).to_f
  end

  def three_way
    windows = three_way_windows
    runs = %i[dev validation holdout].zip(windows).to_h do |split, (win_from, win_to)|
      [ split, run_window(win_from, win_to, split: split.to_s) ]
    end
    ThreeWayResult.new(dev: runs[:dev], validation: runs[:validation], holdout: runs[:holdout])
  end

  def rolling
    windows = rolling_windows.map do |train_from, train_to, test_from, test_to|
      run = run_window(test_from, test_to, split: "walk_forward")
      WindowResult.new(train_from, train_to, test_from, test_to, run)
    end
    aggregate_rolling(windows)
  end

  private

  def three_way_windows
    dev_ratio, val_ratio, = @options[:ratios] || DEFAULT_RATIOS
    usable = (@to_at - @from_at) - (2 * @embargo)
    raise ArgumentError, "window too short for embargo" unless usable.positive?

    dev_end = @from_at + (usable * dev_ratio)
    val_start = dev_end + @embargo
    val_end = val_start + (usable * val_ratio)
    [ [ @from_at, dev_end ], [ val_start, val_end ], [ val_end + @embargo, @to_at ] ]
  end

  def rolling_windows
    train = @options.fetch(:train_seconds).to_f
    test = @options.fetch(:test_seconds).to_f
    step = (@options[:step_seconds] || test).to_f
    build_rolling_schedule(train, test, step)
  end

  def build_rolling_schedule(train, test, step)
    windows = []
    cursor = @from_at
    while cursor + train + @embargo + test <= @to_at
      train_to = cursor + train
      test_from = train_to + @embargo
      windows << [ cursor, train_to, test_from, test_from + test ]
      cursor += step
    end
    windows
  end

  def run_window(win_from, win_to, split:)
    base = @options.except(:ratios, :embargo_seconds, :train_seconds, :test_seconds, :step_seconds)
    Backtest.run(strategy: @strategy, market_ids: @market_ids,
                 **base, from_at: win_from, to_at: win_to, split: split)
  end

  def aggregate_rolling(windows)
    return RollingResult.new([], 0.0, 0.0, 0) if windows.empty?

    RollingResult.new(
      windows,
      average_metric(windows, "total_return_pct"),
      average_metric(windows, "sharpe"),
      windows.sum { |win| win.run.summary["trades_count"].to_i }
    )
  end

  def average_metric(windows, key)
    (windows.sum { |win| win.run.summary[key].to_f } / windows.size).round(6)
  end
end
