# The Storybook's Relative to BTC panel, on the shared RelativeMovement figures.
class Widgets::RelativeMovement < Widget
  props :rows, period: "24H", periods: %w[6H 24H 72H 7D], width: 630, height: 308, attrs: {}

  HEADINGS = [
    [ "Coin", "Watched Coinbase USD market; timestamp is its last matched close in UTC." ],
    [ "vs BTC", "Change in the coin/BTC price ratio over matched endpoints. Positive means outperforming BTC." ],
    [ "USD", "Coin price change over the same observed endpoints." ],
    [ "Beta", "Sensitivity of minute returns to BTC; 1 means the same fitted sensitivity." ],
    [ "Corr.", "Correlation with BTC from −1 to 1, estimated from earlier matched minute returns." ],
    [ "Coverage", "Share of possible minute returns observed in both markets. Missing minutes are excluded." ]
  ].freeze

  def html
    panel("Relative to BTC", toolbar, rows.empty? ? empty : table, footer)
  end

  private

  def toolbar
    Parts::Panel.toolbar(Parts::Tabs.html(tabs: periods, active: period, label: "Period"),
                         el("span", { class: "ob-spacer" }),
                         el("span", { class: "ob-toolbar__note ob-relative__source" }, "Coinbase · USD"))
  end

  def table
    el("div", { class: "ob-relative__scroll" },
       el("table", { class: "ob-relative__table", "aria-label": "Coin performance relative to BTC" },
          el("thead", {}, el("tr", {}, HEADINGS.map do |label, title|
            el("th", { scope: "col", title: title }, label)
          end)),
          el("tbody", {}, rows.map { |row| row(row) })))
  end

  def row(row)
    el("tr", { "data-status": row[:status], title: observed(row) },
       label(row),
       change(row[:relative_return_pct], primary: true), change(row[:asset_return_pct]),
       coefficient(row[:beta]), coefficient(row[:correlation]),
       coverage(row[:coverage]))
  end

  def label(row)
    el("th", { scope: "row" }, el("span", { class: "ob-relative__symbol ob-num" }, row[:symbol]),
       el("span", { class: "ob-relative__status" }, status(row)))
  end

  def coverage(value)
    el("td", { class: value < 0.8 ? "ob-relative__low" : "ob-muted" }, "#{Format.fixed(value * 100, 1)}%")
  end

  def observed(row)
    return "No matched history" unless row[:observed_from] && row[:observed_to]

    "Observed #{row[:observed_from]} to #{row[:observed_to]}"
  end

  def status(row)
    return "Not enough history" if row[:status] == "insufficient_history"
    return "BTC unchanged" if row[:status] == "constant_benchmark"

    at = row[:observed_to] ? "#{row[:observed_to][11, 5]} UTC" : "No matched closes"
    row[:status] == "stale" ? "Stale · #{at}" : at
  end

  def change(value, primary: false)
    tone = value.nil? || value.zero? ? "muted" : Format.direction(value)
    el("td", { class: "ob-relative__change ob-#{tone}#{" ob-relative__primary" if primary}" },
       value.nil? ? "—" : Format.percent(value))
  end

  def coefficient(value) = el("td", {}, value.nil? ? "—" : Format.fixed(value, 2).sub("-", "−"))

  def empty
    el("p", { class: "ob-relative__empty" },
       "Watch BTC-USD and another Coinbase USD pair to compare their movement.")
  end

  def footer
    el("footer", { class: "ob-relative__footer" },
       el("span", {}, "+ vs BTC = outperforming · − = underperforming"),
       el("span", { class: "ob-muted" }, "Calculated by Obelisk · closed minutes only · gaps excluded"))
  end
end
