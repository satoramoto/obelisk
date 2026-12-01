# A candle being built in the feeds process's memory from one market's trades, before it is written
# as a Candle row. `opened_at` is the start of its interval.
class Bar
  attr_reader :key, :opened_at, :interval, :open, :high, :low, :close, :volume, :trades
  attr_accessor :bid_close, :ask_close

  def self.opening(at, interval) = Time.at((at.to_i / interval) * interval).utc

  def initialize(key, opened_at, interval)
    @key = key
    @opened_at = opened_at
    @interval = interval
    @volume = 0.0
    @trades = 0
  end

  def <<(print)
    @open ||= print.price
    @high = [ @high, print.price ].compact.max
    @low = [ @low, print.price ].compact.min
    @close = print.price
    @volume += print.size
    @trades += 1
    self
  end

  def closes_at = opened_at + interval
end
