# The Price Chart's plot (priceChartPlot in ui/): gridlines on round prices, candles with their volume,
# the SMA, the last price's line and tag, time labels and the legend. Where each goes is the Scale's.
class Widgets::PriceChart::Plot
  include Markup

  def initialize(candles:, width:, height:, props:)
    @candles = candles
    @scale = Widgets::PriceChart::Scale.new(candles, width, height)
    @props = props
  end

  def html
    el("svg", frame, grid, rules, @candles.each_with_index.map { |candle, index| candle_mark(candle, index) },
       el("path", { class: "ob-chart-sma", d: sma_path }), last_line, time_labels, legend)
  end

  private

  def s = @scale
  def prop(name) = @props[name]
  def price(value) = Format.price(value, prop(:decimals))
  def last = @candles.last
  def averages = @averages ||= Widgets::PriceChart::Scale.sma(@candles, prop(:sma_period))
  def direction(candle) = candle[:close] >= candle[:open] ? "up" : "down"
  def max_volume = @max_volume ||= [ @candles.pluck(:volume).max, Float::MIN ].max

  def frame
    { class: "ob-price-chart__plot", width: s.width, height: s.height, viewBox: "0 0 #{s.width} #{s.height}",
      role: "img", "aria-label": "#{prop(:symbol)} #{prop(:interval)} candles, last #{price(last[:close])}" }
  end

  def grid
    s.levels.flat_map do |level|
      [ el("line", { class: "ob-chart-grid", **s.gridline(level) }),
        el("text", { class: "ob-chart-axis", **s.grid_label(level) }, price(level)) ]
    end
  end

  def rules
    [ el("line", { class: "ob-chart-rule", x1: s.plot_w, x2: s.plot_w, y1: 0, y2: s.plot_h }),
      el("line", { class: "ob-chart-rule", x1: 0, x2: s.width, y1: s.plot_h, y2: s.plot_h }) ]
  end

  def candle_mark(candle, index)
    el("g", { class: "ob-candle", "data-direction": direction(candle) },
       el("line", s.wick(candle, index)), el("rect", s.body_box(candle, index)),
       el("rect", { class: "ob-candle__volume", **s.volume_box(candle, index, max_volume) }))
  end

  def sma_path
    averages.each_with_index.map do |value, index|
      next "" if value.nil?

      "#{index.zero? || averages[index - 1].nil? ? "M" : "L"}#{s.point(index, value)}"
    end.join(" ")
  end

  def last_line
    close = last[:close]
    [ el("line", { class: "ob-chart-last", "data-direction": direction(last), **s.last_line(close) }), tag(close) ]
  end

  def tag(close)
    el("g", { class: "ob-chart-tag", "data-direction": direction(last) },
       el("rect", s.tag_box(close)), el("text", s.tag_text(close), price(close)))
  end

  # A label on each candle that opens on a multiple of `label_every`: the date at midnight, else the time.
  def time_labels
    @candles.each_with_index.map do |candle, index|
      time = Time.iso8601(candle[:time].to_s).utc
      el("text", { class: "ob-chart-axis", **s.time_label(index) }, time_label(time)) if labelled?(time)
    end
  end

  def labelled?(time) = (time.to_i % prop(:label_every)).zero?
  def time_label(time) = time.strftime(time.seconds_since_midnight.zero? ? "%b %-d" : "%H:%M")

  def legend
    sma = averages.last
    title = "#{prop(:symbol)} · #{prop(:interval)} · #{prop(:source)}"
    [ el("text", { class: "ob-chart-legend", x: 10, y: 20 }, title),
      sma && [ el("line", { class: "ob-chart-legend-swatch", x1: 160, x2: 170, y1: 16.5, y2: 16.5 }),
               el("text", { class: "ob-chart-legend-sma", x: 174, y: 20 },
                  "SMA #{prop(:sma_period)}  #{price(sma)}") ] ]
  end
end
