# Placebo / null-distribution simulator comparing a real backtest against block-shuffled or time-shifted runs.
class Backtest::Placebo
  DEFAULT_ITERATIONS = 10
  DEFAULT_SEED = 42

  Result = Data.define(
    :real_run, :placebo_runs, :real_return_pct, :real_sharpe,
    :mean_null_return_pct, :p95_null_return_pct, :mean_null_sharpe, :p95_null_sharpe,
    :return_p_value, :sharpe_p_value, :beats_placebo
  )

  def self.run(strategy:, market_ids:, **options)
    new(strategy: strategy, market_ids: market_ids, options: options).run
  end

  def initialize(strategy:, market_ids:, options: {})
    @strategy = strategy
    @market_ids = market_ids
    @options = options.to_h.transform_keys(&:to_sym)
    @iterations = (@options[:iterations] || DEFAULT_ITERATIONS).to_i
    @mode = (@options[:mode] || :block_shuffle).to_sym
    @seed = (@options[:seed] || DEFAULT_SEED).to_i
  end

  def run
    real = @options[:real_run] || Backtest.run(strategy: @strategy, market_ids: @market_ids, **base_options)
    placebos = Array.new(@iterations) { |idx| run_placebo(idx) }
    build_result(real, placebos)
  end

  private

  def run_placebo(index)
    opts = base_options.merge(split: "placebo").merge(null_transform(index))
    Backtest.run(strategy: @strategy, market_ids: @market_ids, **opts)
  end

  def null_transform(index)
    if @mode == :time_shift
      span = @options.fetch(:to_at) - @options.fetch(:from_at)
      { time_shift: span * (index + 1) / (@iterations + 1).to_f }
    else
      { block_shuffle: @options[:block_seconds] || true, seed: @seed + index }
    end
  end

  def base_options
    @options.except(:iterations, :mode, :block_seconds, :seed, :real_run)
  end

  def build_result(real, placebos)
    real_ret = real.summary["total_return_pct"].to_f
    real_sh = real.summary["sharpe"].to_f
    null_rets = placebos.map { |run| run.summary["total_return_pct"].to_f }
    null_shs = placebos.map { |run| run.summary["sharpe"].to_f }
    summarize(real, placebos, [ real_ret, real_sh ], [ null_rets, null_shs ])
  end

  def summarize(real, placebos, real_stats, null_stats)
    real_ret, real_sh = real_stats
    null_rets, null_shs = null_stats
    p95_ret = percentile(null_rets, 0.95)
    p95_sh = percentile(null_shs, 0.95)
    Result.new(
      real_run: real, placebo_runs: placebos, real_return_pct: real_ret, real_sharpe: real_sh,
      mean_null_return_pct: mean(null_rets), p95_null_return_pct: p95_ret,
      mean_null_sharpe: mean(null_shs), p95_null_sharpe: p95_sh,
      return_p_value: p_value(real_ret, null_rets), sharpe_p_value: p_value(real_sh, null_shs),
      beats_placebo: placebos.any? && real_ret > p95_ret && real_sh > p95_sh
    )
  end

  def mean(values)
    values.empty? ? 0.0 : (values.sum / values.size.to_f).round(6)
  end

  def percentile(values, quantile)
    return 0.0 if values.empty?

    sorted = values.sort
    index = ((sorted.size - 1) * quantile).ceil
    sorted[index].round(6)
  end

  def p_value(observed, null_values)
    return 1.0 if null_values.empty?

    exceeding = null_values.count { |val| val >= observed }
    ((exceeding + 1).to_f / (null_values.size + 1)).round(6)
  end
end
