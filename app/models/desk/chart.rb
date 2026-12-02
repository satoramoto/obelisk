# The Price Chart's candles for one pair at the interval picked: the last COUNT of them, room to scroll
# back on the chart, ours from the minute candles the feeds build from the trades (PairCandles). One
# statement.
class Desk::Chart
  COUNT = 300
  INTERVALS = { "1m" => 1.minute, "5m" => 5.minutes, "15m" => 15.minutes, "1H" => 1.hour, "4H" => 4.hours,
                "1D" => 1.day }.freeze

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
end
