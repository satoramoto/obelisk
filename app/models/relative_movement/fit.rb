# Ordinary least squares on matched minute log returns, with an intercept. These are descriptive
# estimates from the preceding observations. The newest observation is held out by Row.
class RelativeMovement::Fit
  MIN_SAMPLES = 60

  attr_reader :beta, :alpha, :correlation

  def initialize(pairs)
    return if pairs.size < MIN_SAMPLES

    x, y = pairs.transpose
    dx, dy = [ x, y ].map { |values| Arbitrage::LeadLag.deviations(values) }
    variance = Arbitrage::LeadLag.squares(dx)
    return if variance.zero?

    fit(x, y, dx.zip(dy).sum { |a, b| a * b } / variance)
    @correlation = Arbitrage::LeadLag.pearson(pairs)
  end

  def fit(benchmark, asset, beta)
    @beta = beta
    @alpha = asset.sum / asset.size - beta * benchmark.sum / benchmark.size
  end
  private :fit

  def expected(benchmark_return) = (alpha + beta * benchmark_return if beta)
end
