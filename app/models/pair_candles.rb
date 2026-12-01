# Candles for whole pairs (BTC against USD on every exchange), at any interval, from the exchanges'
# one-minute candles. These are **ours** (docs/feeds.md, "Candles"): a pair's minute is the mean of
# its exchanges' opens and closes, the highest high and lowest low, and their volumes summed; a longer
# candle is its minutes' first open, highest high, lowest low, last close and summed volume.
class PairCandles
  Candle = Data.define(:time, :open, :high, :low, :close, :volume) do
    def to_h = super.merge(time: time.iso8601)
  end

  attr_reader :pairs, :from, :to, :interval

  # `pairs` are Pairs; candles are `interval` seconds long, from `from` to `to`.
  def initialize(pairs, from:, to: Time.current, interval: 60)
    @pairs = pairs
    @from = Time.at((from.to_i / interval) * interval).utc
    @to = to
    @interval = interval
  end

  # { "BTC-USD" => [Candle, ...] } oldest first, one statement for every pair.
  def by_symbol = @by_symbol ||= pairs.to_h { |pair| [ pair.symbol, candles(minutes[pair.symbol] || {}) ] }

  def [](symbol) = by_symbol.fetch(symbol, [])

  private

  def markets = Market.where(base: pairs.map(&:base), quote: pairs.map(&:quote))

  # { symbol => { minute => [[open, high, low, close, volume], ...] } }
  def minutes
    @minutes ||= ::Candle.minutes.of(markets).between(from, to).joins(:market).order(:opened_at)
                         .pluck("markets.base", "markets.quote", :opened_at, :open, :high, :low, :close, :volume)
                         .each_with_object({}) do |(base, quote, at, *figures), by_symbol|
      ((by_symbol["#{base}-#{quote}"] ||= {})[at] ||= []) << figures
    end
  end

  def candles(minutes)
    minutes.group_by { |at, _| Time.at((at.to_i / interval) * interval).utc }.map do |time, rows|
      combine(time, rows.map { |_, venues| across(venues) })
    end
  end

  # One minute of a pair, from each exchange's candle for it.
  def across(venues)
    opens, highs, lows, closes, volumes = venues.transpose
    [ opens.sum / opens.size, highs.max, lows.min, closes.sum / closes.size, volumes.sum ]
  end

  def combine(time, minutes)
    Candle.new(time: time, open: minutes.first[0], high: minutes.map { |m| m[1] }.max,
               low: minutes.map { |m| m[2] }.min, close: minutes.last[3], volume: minutes.sum { |m| m[4] })
  end
end
