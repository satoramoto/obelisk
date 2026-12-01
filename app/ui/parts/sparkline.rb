# A small line of recent closes, toned by the change over its span (the Watchlist Row's 48 × 16).
class Parts::Sparkline < Part
  INSET = 0.75

  props :points, width: 48, height: 16

  # The points as an SVG path across width × height, inset by half a stroke.
  def self.path(points, width, height)
    return "" if points.size < 2

    min, max = points.minmax
    scale = { min: min, span: (max - min).zero? ? 1 : max - min, last: points.size - 1, width: width,
              inner: height - (INSET * 2) }
    points.each_with_index.map { |value, index| point(value, index, scale) }.join(" ")
  end

  def self.point(value, index, scale)
    x = index.to_f / scale[:last] * scale[:width]
    y = INSET + ((1 - (value - scale[:min]).fdiv(scale[:span])) * scale[:inner])
    "#{index.zero? ? "M" : "L"}#{Format.fixed(x, 1)} #{Format.fixed(y, 1)}"
  end

  def html
    el("svg", { class: "ob-sparkline", "data-direction": direction, width: width, height: height,
                viewBox: "0 0 #{width} #{height}", fill: "none", "aria-hidden": "true" },
       el("path", { d: self.class.path(points, width, height), stroke: "currentColor", "stroke-width": 1.2,
                    "stroke-linejoin": "round", "stroke-linecap": "round" }))
  end

  private

  def direction = points.size < 2 || points.last >= points.first ? "up" : "down"
end
