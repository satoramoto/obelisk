# Widget/Gaps: every time one exchange's bid for the coin stood above another's ask for at least $1k,
# walked through both books (Dislocation): when it opened, the route, how wide it got before and after
# fees, how long it lasted and how deep it went. A bar a hour shows when they happen.
class Widgets::GapLog < Widget
  BAR_H = 44

  props :symbol, :gaps, :hours, hour_labels: [ "24h ago", "12h ago", "Now" ], filter: "All",
                                filters: [ "All", "Net > 0" ], link: "amber", width: 1268, height: 478, attrs: {}

  def self.median(values)
    return 0 if values.empty?

    sorted = values.sort
    mid = sorted.size / 2
    sorted.size.odd? ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2.0
  end

  def html
    panel("Gaps", toolbar, summary, columns, rows)
  end

  private

  def shown
    @shown ||= filter == "Net > 0" ? gaps.select { |gap| gap[:net_bps]&.positive? } : gaps
  end

  def toolbar
    Parts::Panel.toolbar(Parts::Tabs.html(tabs: filters, active: filter, label: "Filter"),
                         el("span", { class: "ob-spacer" }),
                         el("span", { class: "ob-toolbar__note" }, "books crossed for $1k or more · last 24h"))
  end

  def stat(label, value)
    el("span", { class: "ob-gaps__stat" }, el("span", { class: "ob-muted" }, label),
       el("span", { class: "ob-num" }, value))
  end

  def summary
    el("div", { class: "ob-gaps__summary" }, stat("Gaps", shown.size.to_s),
       stat("Open now", shown.count { |gap| gap[:open] }.to_s), stat("Median", median), stat("Widest", widest), bars)
  end

  def median = Format.lasted(self.class.median(shown.map { |gap| gap[:seconds] }))
  def widest = shown.empty? ? "—" : Format.bps(shown.map { |gap| gap[:peak_bps] }.max)

  def bars
    w = hours.size * 8
    el("svg", { class: "ob-gaps__hours", width: w, height: BAR_H + 12, viewBox: "0 0 #{w} #{BAR_H + 12}", role: "img",
                "aria-label": "Gaps opened each hour, last 24 hours" },
       hours.each_with_index.map { |count, i| bar(count, i) }, hour_labels.each_with_index.map do |label, i|
                                                                 axis(label, i)
                                                               end)
  end

  def bar(count, index)
    tall = ((count.fdiv([ 1, *hours ].max) * BAR_H) + 0.5).floor
    el("rect", { class: "ob-gaps__bar", x: index * 8, y: BAR_H - tall, width: 6, height: tall })
  end

  def axis(label, index)
    last = hour_labels.size - 1
    anchor = if index.zero?
               "start"
             elsif index == last
               "end"
             else
               "middle"
             end
    el("text", { class: "ob-chart-axis", x: Format.fixed(index.fdiv(last) * hours.size * 8, 1), y: BAR_H + 10,
                 "text-anchor": anchor }, label)
  end

  def columns
    Parts::Panel.columns([ { label: "Opened", width: 80 }, { label: "Buy → sell", width: 110 },
                           { label: "Widest", width: 80, align: "end" }, { label: "Net", width: 80, align: "end" },
                           { label: "Lasted", width: 70, align: "end" }, { label: "Depth", width: 60, align: "end" },
                           { label: "" } ])
  end

  def rows
    return el("p", { class: "ob-empty" }, "No gaps for #{symbol} in the last 24 hours.") if shown.empty?

    el("div", { class: "ob-gaps__rows", role: "rowgroup" }, shown.map { |gap| row(gap) })
  end

  def row(gap)
    el("div", { class: "ob-gaps__row ob-num", role: "row", "data-open": gap[:open] ? "true" : nil },
       figure("ob-gaps__time", gap[:time]), route(gap), *figures(gap))
  end

  # Its widest edge, net edge, how long it lasted and how deep it went.
  def figures(gap)
    [ figure("ob-gaps__figure ob-up", Format.bps(gap[:peak_bps])), net(gap[:net_bps]),
      figure("ob-gaps__figure", gap[:open] ? "open" : Format.lasted(gap[:seconds])),
      figure("ob-gaps__figure", Format.dollars(gap[:size])) ]
  end

  def route(gap)
    el("span", { class: "ob-gaps__route", role: "cell" }, Parts::VenueTag.html(venue: gap[:buy]), "→",
       Parts::VenueTag.html(venue: gap[:sell]))
  end

  def figure(classes, text) = el("span", { class: classes, role: "cell" }, text)

  def net(value)
    tone = if value.nil?
             "ob-muted"
           elsif value.positive?
             "ob-up"
           else
             "ob-down"
           end
    el("span", { class: "ob-gaps__figure #{tone}", role: "cell" }, value.nil? ? "fee not set" : Format.bps(value))
  end
end
