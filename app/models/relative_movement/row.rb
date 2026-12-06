# A coin's relative performance over observed endpoints, plus its most recent matched minute's
# deviation from a regression fitted exclusively on earlier matched minute returns.
class RelativeMovement::Row
  attr_reader :symbol, :exchange, :benchmark, :window

  def initialize(market, benchmark, closes, window:)
    @symbol = market.symbol
    @exchange = market.exchange
    @benchmark = benchmark.symbol
    @closes = closes
    @window = window
  end

  def observed_from = @closes.first&.first&.+(RelativeMovement::INTERVAL)
  def observed_to = @closes.last&.first&.+(RelativeMovement::INTERVAL)
  def matched_minutes = @closes.size
  def return_samples = returns.size
  def training_samples = [ return_samples - 1, 0 ].max
  def expected_samples = ((window.end - window.begin) / RelativeMovement::INTERVAL).to_i - 1
  def coverage = return_samples.fdiv(expected_samples)
  def asset_return_pct = change(1)
  def benchmark_return_pct = change(2)
  delegate :beta, to: :fit
  delegate :correlation, to: :fit
  def latest_at = returns.last&.first&.+(RelativeMovement::INTERVAL)

  def relative_return_pct
    return if @closes.size < 2

    ((@closes.last[1] / @closes.last[2]) / (@closes.first[1] / @closes.first[2]) - 1) * 100
  end

  def latest_return_bps = returns.last&.last&.last&.*(10_000)

  def expected_return_bps
    fit.expected(returns.last.last.first) * 10_000 if beta
  end

  def residual_bps = (latest_return_bps - expected_return_bps if beta)

  def status
    return "insufficient_history" if training_samples < RelativeMovement::Fit::MIN_SAMPLES
    return "constant_benchmark" unless beta

    latest_at == window.end ? "ready" : "stale"
  end

  private

  def fit = @fit ||= RelativeMovement::Fit.new(returns[0...-1].map(&:last))

  def change(index)
    (@closes.last[index] / @closes.first[index] - 1) * 100 if @closes.size >= 2
  end

  # Exactly adjacent minute closes. A gap is excluded from the fit and the sample count.
  def returns
    @returns ||= @closes.each_cons(2).filter_map do |before, after|
      next unless after[0] - before[0] == RelativeMovement::INTERVAL

      [ after[0], [ Math.log(after[2] / before[2]), Math.log(after[1] / before[1]) ] ]
    end
  end
end
