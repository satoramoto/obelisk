# Where the Price Chart's plot puts things: a candle's slot and body across, a price up, round steps
# for the gridlines and the SMA of the closes (priceChartPlot in ui/, its arithmetic unchanged).
# Attributes come back as the plot writes them, to one decimal.
class Widgets::PriceChart::Scale
  AXIS_RIGHT = 72
  AXIS_BOTTOM = 22
  VOLUME_SHARE = 0.12

  attr_reader :width, :height, :min, :max

  # A round step for about `count` gridlines across `span`: 1, 2 or 5 × 10^n.
  def self.nice_step(span, count = 6)
    raw = span / count.to_f
    power = 10.0**Math.log10(raw).floor
    unit = raw / power
    step = [ [ 1.5, 1 ], [ 3.5, 2 ], [ 7.5, 5 ] ].find { |below, _| unit < below }&.last || 10
    step * power
  end

  # Simple moving average of closes; nil until `period` candles have closed.
  def self.sma(candles, period)
    sum = 0.0
    candles.each_with_index.map do |candle, index|
      sum += candle[:close]
      sum -= candles[index - period][:close] if index >= period
      index >= period - 1 ? sum / period : nil
    end
  end

  def initialize(candles, width, height)
    @count = candles.size
    @width = width
    @height = height
    lows = candles.pluck(:low).min
    highs = candles.pluck(:high).max
    pad = (highs - lows) * 0.08
    @min = lows - pad
    @max = highs + pad
  end

  def plot_w = width - AXIS_RIGHT
  def plot_h = height - AXIS_BOTTOM
  def price_h = (plot_h * (1 - VOLUME_SHARE)) - 8
  def slot = plot_w.to_f / @count
  def body = (slot * 0.62).clamp(1, 9)
  def x(index) = (slot * index) + (slot / 2)
  def y(value) = 8 + ((1 - ((value - min) / (max - min))) * (price_h - 8))

  # The round prices the gridlines are drawn at, low to high.
  def levels
    step = self.class.nice_step(max - min)
    level = (min / step).ceil * step
    [].tap do |levels|
      while level <= max
        levels << level
        level += step
      end
    end
  end

  # A gridline at a price, and its label.
  def gridline(level) = { x1: 0, x2: plot_w, y1: f(y(level)), y2: f(y(level)) }
  def grid_label(level) = { x: plot_w + 8, y: f(y(level) + 3) }

  # One candle's wick, body and volume bar.
  def wick(candle, index) = { x1: f(x(index)), x2: f(x(index)), y1: f(y(candle[:high])), y2: f(y(candle[:low])) }

  def body_box(candle, index)
    top = y(candle.values_at(:open, :close).max)
    bottom = y(candle.values_at(:open, :close).min)
    { x: left(index), y: f(top), width: f(body), height: f([ 1, bottom - top ].max), rx: 1 }
  end

  def volume_box(candle, index, max_volume)
    height = candle[:volume] / max_volume * plot_h * VOLUME_SHARE
    { x: left(index), y: f(plot_h - height), width: f(body), height: f(height) }
  end

  # The last price: its line across the plot, and its tag on the axis.
  def last_line(price) = { x1: 0, x2: plot_w, y1: f(y(price)), y2: f(y(price)) }
  def tag_box(price) = { x: plot_w + 4, y: f(y(price) - 8), width: AXIS_RIGHT - 8, height: 16, rx: 2 }
  def tag_text(price) = { x: plot_w + 10, y: f(y(price) + 3.5) }

  # A time label under a candle, and a point of the SMA's path.
  def time_label(index) = { x: f(x(index) - 4), y: plot_h + 15 }
  def point(index, value) = "#{f(x(index))} #{f(y(value))}"

  private

  def f(value) = Format.fixed(value, 1)
  def left(index) = f(x(index) - (body / 2))
end
