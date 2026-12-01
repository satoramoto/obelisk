# Closing prices of several markets on one clock, for the analytics to come (factor models, regimes,
# the what-if simulator: docs/analytics.md). A minute a market did not trade in carries its last close
# forward; minutes before a market's first close are left out for all, so every row is complete.
class PriceHistory
  attr_reader :markets, :from, :to

  def initialize(markets, from:, to:, interval: 60)
    @markets = markets.to_a
    @from = from
    @to = to
    @interval = interval
  end

  # [[time, [close of each market, in the order given]], ...]
  def closes = @closes ||= aligned(markets.map { |market| series[market.id] || {} })

  # Log returns between consecutive rows: [[time, [return of each market]], ...]
  def returns
    closes.each_cons(2).map do |(_, before), (at, after)|
      [ at, after.zip(before).map { |now, prior| Math.log(now / prior) } ]
    end
  end

  private

  # { market id => { time => close } }, one statement.
  def series
    Candle.where(interval: @interval).of(Market.where(id: markets.map(&:id))).between(from, to)
          .pluck(:market_id, :opened_at, :close)
          .each_with_object(Hash.new do |hash, id|
                              hash[id] = {}
                            end) { |(id, at, close), by_market| by_market[id][at] = close }
  end

  def aligned(series)
    last = Array.new(series.size)
    series.flat_map(&:keys).uniq.sort.filter_map do |at|
      series.each_with_index { |closes, i| last[i] = closes.fetch(at, last[i]) }
      [ at, last.dup ] if last.all?
    end
  end
end
