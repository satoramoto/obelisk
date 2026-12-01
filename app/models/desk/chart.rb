# The Price Chart's candles for one pair at the interval picked: the last COUNT of them, ours from
# the exchanges' minute candles (PairCandles). One statement.
class Desk::Chart
  COUNT = 120
  INTERVALS = { "1m" => 1.minute, "5m" => 5.minutes, "15m" => 15.minutes, "1H" => 1.hour, "4H" => 4.hours,
                "1D" => 1.day }.freeze
  # Time labels: every this many seconds, about eight across the chart.
  LABELS = { "1m" => 15.minutes, "5m" => 1.hour, "15m" => 3.hours, "1H" => 6.hours, "4H" => 1.day,
             "1D" => 1.week }.freeze

  attr_reader :interval

  def initialize(pair, interval, now: Time.current)
    @pair = pair
    @interval = interval
    @now = now
  end

  def candles
    seconds = INTERVALS.fetch(interval).to_i
    PairCandles.new([ @pair ], from: @now - (seconds * COUNT), to: @now, interval: seconds)[@pair.symbol].map(&:to_h)
  end

  def label_every = LABELS.fetch(interval).to_i
end
