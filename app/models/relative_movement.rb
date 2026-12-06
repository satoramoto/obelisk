# Watched coins against one benchmark on the same exchange and quote currency. One read for markets
# and one for closed minute candles. Missing minutes stay missing in the return samples.
class RelativeMovement
  INTERVAL = 60

  attr_reader :from, :to

  def initialize(exchange: "coinbase", benchmark: "BTC-USD", hours: 24, now: Time.current)
    raise ArgumentError, "hours must be between 1 and 168" unless hours.between?(1, 168)

    @exchange = exchange
    @benchmark = benchmark
    @to = Time.at(now.to_i / INTERVAL * INTERVAL).utc
    @from = @to - hours.hours
  end

  def rows
    benchmark = markets.find { |market| market.symbol == @benchmark }
    return [] unless benchmark

    markets.select { |market| market.quote == benchmark.quote && market != benchmark }.map do |market|
      Row.new(market, benchmark, paired(market, benchmark), window: from...to)
    end
  end

  private

  def markets = @markets ||= Market.watched.on(@exchange).ordered.to_a

  def series
    @series ||= Candle.minutes.of(Market.where(id: markets.map(&:id))).between(from, to).chronological
                      .pluck(:market_id, :opened_at, :close).group_by(&:first)
                      .transform_values { |rows| rows.to_h { |_, at, close| [ at, close ] } }
  end

  # [opening time, coin close, benchmark close], only where both have a positive, finite close.
  def paired(market, benchmark)
    reference = series.fetch(benchmark.id, {})
    series.fetch(market.id, {}).filter_map do |at, close|
      other = reference[at]
      [ at, close, other ] if [ close, other ].all? { |price| price&.finite? && price.positive? }
    end
  end
end
