# Market Compare's lines: every watched pair's % change from the start of the period, on the same
# times, the linked pair first. One statement.
class Desk::Compare
  PERIODS = { "24H" => 24.hours, "7D" => 7.days, "30D" => 30.days }.freeze
  POINTS = 48
  TICKS = 5
  COLORS = %w[amber violet cyan lime neutral].freeze

  def initialize(pairs, period, first:, now: Time.current)
    @pairs = pairs.sort_by { |pair| pair.symbol == first ? 0 : 1 }.first(COLORS.size)
    @period = PERIODS.fetch(period)
    @now = now
  end

  def series
    candles = PairCandles.new(@pairs, from: @now - @period, to: @now, interval: (@period / POINTS).to_i)
    @pairs.each_with_index.filter_map do |pair, index|
      points = change(candles[pair.symbol])
      { label: pair.base, color: COLORS[index], points: points } if points.size > 1
    end
  end

  # Labels under the plot, from the period's start to now.
  def ticks
    format = @period > 1.day ? "%b %-d" : "%H:%M"
    (0...(TICKS - 1)).map { |i| (@now - @period + (@period * i / (TICKS - 1))).utc.strftime(format) } + [ "Now" ]
  end

  private

  def change(candles)
    return [] if candles.empty?

    start = candles.first.open
    [ 0.0 ] + candles.map { |candle| (candle.close - start) / start * 100 }
  end
end
