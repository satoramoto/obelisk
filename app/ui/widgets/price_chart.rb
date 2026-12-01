# Widget/Price Chart: candles for one market, aggregated across venues or from one, with volume under
# them, an SMA, and the last price tagged on the axis. Read-only in v1.
class Widgets::PriceChart < Widget
  HEADER = 36
  TOOLBAR = 35
  VIEWS = %w[Candles Indicators].freeze
  INTERVALS = %w[1m 5m 15m 1H 4H 1D 1W].freeze

  props :symbol, :candles,
        interval: "1H", intervals: INTERVALS, source: "Aggregated", sma_period: 12, link: "amber",
        width: 760, height: 460, decimals: 2, label_every: 6.hours.to_i, attrs: {}, empty: nil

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

    Widgets::PriceChart::Plot.new(candles: candles, width: width - 2, height: height - HEADER - TOOLBAR - 2,
                                  props: props).html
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
