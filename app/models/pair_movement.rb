# All watched markets on one venue and quote. The O(markets × candles) return panel is shared by
# every comparison: A/B's log return is A's minus B's. Only the latest matrix is quadratic in size.
class PairMovement
  INTERVALS = { "1m" => 60, "5m" => 300, "15m" => 900, "1H" => 3600, "4H" => 14_400, "1D" => 86_400 }.freeze
  DEFAULTS = { exchange: "coinbase", quote: "USD", interval: "5m", hours: 168, threshold_bps: 10 }.freeze

  attr_reader :options, :from, :to, :seconds

  def initialize(options = {}, now: Time.current)
    @options = DEFAULTS.merge(options)
    validate!
    @seconds = INTERVALS.fetch(@options[:interval])
    @to = Bar.opening(now, seconds)
    @from = Bar.opening(to - @options[:hours].hours, seconds)
  end

  def symbols = markets.map(&:symbol)
  def expected_samples = ((to - from) / seconds).to_i

  def matrix
    symbols.map do |asset|
      { symbol: asset, cells: symbols.map { |benchmark| latest(asset, benchmark) } }
    end
  end

  def chain(asset:, benchmark:)
    raise ArgumentError, "Choose two different watched markets with the same quote" unless comparable?(asset, benchmark)

    PairMovement::Chain.new(relative(asset, benchmark), interval: seconds, threshold: options[:threshold_bps],
                                                        window: from...to)
  end

  # Every observed relative return, in log-return basis points, keyed by candle closing time.
  def relative(asset, benchmark)
    reference = returns.fetch(benchmark, {})
    returns.fetch(asset, {}).filter_map do |at, value|
      [ at, (value - reference[at]) * 10_000 ] if reference.key?(at)
    end.to_h
  end

  private

  def validate!
    raise ArgumentError, "Unsupported candle interval" unless INTERVALS.key?(options[:interval])
    raise ArgumentError, "Window must be 1–720 hours" unless options[:hours].between?(1, 720)
    raise ArgumentError, "Threshold must be 0–1000 basis points" unless options[:threshold_bps].between?(0, 1000)
  end

  def watched = Market.watched.on(options[:exchange]).quoted_in(options[:quote])
  def markets = @markets ||= watched.ordered.to_a

  def returns
    @returns ||= begin
      by_id = CandleReturns.new(watched, window: from...to, interval: seconds).by_market
      markets.to_h { |market| [ market.symbol, by_id.fetch(market.id, {}) ] }
    end
  end

  def comparable?(asset, benchmark) = asset != benchmark && ([ asset, benchmark ] - symbols).empty?

  def latest(asset, benchmark)
    a = returns.fetch(asset, {})[to]
    b = returns.fetch(benchmark, {})[to]
    { benchmark: benchmark, return_bps: a && b ? (a - b) * 10_000 : nil }
  end
end
