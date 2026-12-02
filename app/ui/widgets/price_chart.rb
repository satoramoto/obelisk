# Widget/Price Chart: candles for one market, aggregated across venues or from one, with volume under
# them, an SMA, and the last price tagged on the axis. Read-only in v1.
#
# The plot is TradingView's Lightweight Charts (Apache-2.0), drawn in the browser by
# ui/src/live/price_chart.js (price_chart_controller.js) from the candles written into the markup.
# This writes the frame, the toolbar, the legend and the data, as priceChartView in ui/ does.
class Widgets::PriceChart < Widget
  VIEWS = %w[Candles Indicators].freeze
  INTERVALS = %w[1m 5m 15m 1H 4H 1D 1W].freeze

  props :symbol, :candles,
        interval: "1H", intervals: INTERVALS, source: "Aggregated", sma_period: 12, link: "amber",
        width: 760, height: 460, decimals: 2, attrs: {}, empty: nil

  # Simple moving average of closes; nil until `period` candles have closed.
  def self.sma(candles, period)
    sum = 0.0
    candles.each_with_index.map do |candle, index|
      sum += candle[:close]
      sum -= candles[index - period][:close] if index >= period
      index >= period - 1 ? sum / period : nil
    end
  end

  # The candles as the chart reads them: [[time, open, high, low, close, volume], …], time in Unix
  # seconds (UTC), each number as JavaScript's String(number) writes it (chartSeries in ui/).
  def self.series(candles)
    rows = candles.map do |c|
      [ Time.iso8601(c[:time].is_a?(String) ? c[:time] : c[:time].iso8601).to_i,
        *c.values_at(:open, :high, :low, :close, :volume) ].map { |value| Markup.number(value) }.join(",")
    end
    "[#{rows.map { |row| "[#{row}]" }.join(",")}]"
  end

  def html
    panel("Chart", Parts::Panel.toolbar(Parts::Tabs.html(tabs: intervals, active: interval, label: "Interval"),
                                        el("span", { class: "ob-toolbar__rule" }),
                                        Parts::Tabs.html(tabs: VIEWS, active: "Candles", label: "Chart"),
                                        el("span", { class: "ob-spacer" }), ohlc),
          el("div", { class: "ob-price-chart__body" }, plot))
  end

  private

  def plot
    return el("p", { class: "ob-empty" }, empty) if candles.empty?

    canvas = { class: "ob-price-chart__canvas", "data-price-chart-target": "canvas", "data-turbo-permanent": true }
    el("div", plot_attrs, el("div", canvas), legend)
  end

  def plot_attrs
    { class: "ob-price-chart__plot", "data-controller": "price-chart",
      "data-price-chart-candles-value": self.class.series(candles),
      "data-price-chart-view-value": "#{symbol} #{interval}", "data-price-chart-sma-value": sma_period,
      "data-price-chart-decimals-value": decimals,
      role: "img", "aria-label": "#{symbol} #{interval} candles, last #{Format.price(candles.last[:close], decimals)}" }
  end

  def legend
    sma = self.class.sma(candles, sma_period).last
    el("div", { class: "ob-chart-legend" },
       el("span", { class: "ob-chart-legend__title" }, "#{symbol} · #{interval} · #{source}"),
       sma && el("span", { class: "ob-chart-legend__sma" }, el("span", { class: "ob-chart-legend__swatch" }),
                 "SMA #{sma_period}  #{Format.price(sma, decimals)}"))
  end

  # The last candle's open, high, low and close.
  def ohlc
    last = candles.last
    return el("dl", { class: "ob-ohlc" }) unless last

    tone = last[:close] >= last[:open] ? "ob-up" : "ob-down"
    el("dl", { class: "ob-ohlc" }, ohlc_item("O", last[:open]), ohlc_item("H", last[:high]),
       ohlc_item("L", last[:low]), ohlc_item("C", last[:close], tone))
  end

  def ohlc_item(key, value, tone = nil)
    el("div", { class: "ob-ohlc__item" }, el("dt", {}, key),
       el("dd", { class: "ob-num #{tone}".strip }, Format.price(value, decimals)))
  end
end
