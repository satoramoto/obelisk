# Widget/Recent Trades: the tape, newest first, every venue merged unless one is picked. A print at or
# over the large-trade threshold (in the quote currency) is filled in its side's colour.
class Widgets::RecentTrades < Widget
  props :symbol, :base, :quote, :trades,
        large_at: 50_000, large_only: false, source: "Aggregated", link: "amber", width: 320, height: 440, attrs: {},
        empty: nil

  def self.large_label(amount)
    amount >= 1000 ? "≥ $#{Markup.number(amount / 1000.0)}k" : "≥ $#{Markup.number(amount)}"
  end

  def html
    panel("Trades", toolbar, columns, rows)
  end

  private

  def columns
    Parts::Panel.columns([ { label: "Price #{quote}", width: 100 }, { label: "Size #{base}", width: 80, align: "end" },
                           { label: "" }, { label: "Venue", width: 30 }, { label: "Time", width: 70, align: "end" } ])
  end

  def toolbar
    large = self.class.large_label(large_at)
    Parts::Panel.toolbar(Parts::Tabs.html(tabs: [ "All", large ], active: large_only ? large : "All", label: "Filter"),
                         el("span", { class: "ob-spacer" }), el("span", { class: "ob-toolbar__note" }, source))
  end

  def shown
    rows = trades.map { |trade| trade.merge(large: trade[:price] * trade[:size] >= large_at) }
    large_only ? rows.select { |trade| trade[:large] } : rows
  end

  def rows
    return el("p", { class: "ob-empty" }, empty) if shown.empty? && empty

    el("div", { class: "ob-recent-trades__rows", role: "rowgroup" }, shown.map { |trade| Parts::TradeRow.html(trade) })
  end
end
