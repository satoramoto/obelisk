# Widget/Market Compare: several markets as % change from the period start, so different price scales
# compare directly. Its own link group (cyan) lets it follow a different selection than the chart.
class Widgets::MarketCompare < Widget
  HEADER = 36
  TOOLBAR = 35
  LEGEND = 26
  AXIS_RIGHT = 48
  AXIS_BOTTOM = 20

  props :series, period: "24H", periods: %w[24H 7D 30D YTD], ticks: [ "00:00", "06:00", "12:00", "18:00", "Now" ],
                 link: "cyan", width: 560, height: 340, attrs: {}

  # The symmetric range the gridlines span: the largest move rounded to an even percent, letting a line
  # run up to half a percent past the outer gridline.
  def self.range(series)
    largest = [ 1, *series.flat_map { |s| s[:points].map(&:abs) } ].max
    [ 2, ((largest - 0.5) / 2.0).ceil * 2 ].max
  end

  def html
    panel("Compare", Parts::Panel.toolbar(Parts::Tabs.html(tabs: periods, active: period, label: "Period"),
                                          el("span", { class: "ob-spacer" }),
                                          el("span", { class: "ob-toolbar__note" }, "% change, normalized")),
          legend, plot)
  end

  private

  def plot_w = width - 2 - AXIS_RIGHT
  def plot_h = height - 2 - HEADER - TOOLBAR - LEGEND - AXIS_BOTTOM
  def range = @range ||= self.class.range(series)
  def y(value) = 14 + ((range - value).fdiv(range * 2) * (plot_h - 28))
  def end_of(series) = series[:points].last

  def legend
    el("ul", { class: "ob-compare__legend" }, series.map do |s|
      el("li", { class: "ob-compare__key", "data-link": s[:color] }, el("span", { class: "ob-compare__swatch" }),
         el("span", { class: "ob-compare__label" }, s[:label]),
         el("span", { class: "ob-num ob-#{Format.direction(end_of(s))}" }, Format.percent(end_of(s))))
    end)
  end

  def plot
    w = width - 2
    h = plot_h + AXIS_BOTTOM
    el("svg", { class: "ob-compare__plot", width: w, height: h, viewBox: "0 0 #{number(w)} #{number(h)}", role: "img",
                "aria-label": "% change over #{period}" },
       levels.map { |level| gridline(level) }, series.map { |s| line(s) }, axis)
  end

  def levels
    (0..4).map { |i| range - (i * range / 2.0) }
  end

  def gridline(level)
    at = Format.fixed(y(level), 1)
    [ el("line", { class: level.zero? ? "ob-compare__zero" : "ob-chart-grid", x1: 0, x2: plot_w, y1: at, y2: at }),
      el("text", { class: "ob-chart-axis", x: plot_w + 8, y: Format.fixed(y(level) + 3, 1) },
         level.zero? ? "0%" : Format.percent(level, 0)) ]
  end

  def line(series)
    points = series[:points]
    el("g", { class: "ob-compare__series", "data-link": series[:color] }, el("path", { d: path(points) }),
       el("circle", { cx: Format.fixed(plot_w, 1), cy: Format.fixed(y(points.last), 1), r: 3 }))
  end

  def path(points)
    points.each_with_index.map do |p, i|
      "#{i.zero? ? "M" : "L"}#{x(i, points.size)} #{Format.fixed(y(p), 1)}"
    end.join(" ")
  end

  # The i-th of `count` points spread across the plot.
  def x(index, count) = Format.fixed(index.fdiv(count - 1) * plot_w, 1)

  def axis
    ticks.each_with_index.map do |tick, i|
      el("text", { class: "ob-chart-axis", x: x(i, ticks.size), y: plot_h + 14, "text-anchor": anchor(i) }, tick)
    end
  end

  def anchor(index)
    return "start" if index.zero?

    index == ticks.size - 1 ? "end" : "middle"
  end
end
