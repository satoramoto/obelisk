# Widget/Watchlist: markets with a sparkline, last and 24h change, filtered by list. Picking a row
# loads that market into the widget's link group.
class Widgets::Watchlist < Widget
  props :rows, selected: nil, list: "Favorites", lists: %w[Favorites Majors DeFi L2 All], query: "", link: "amber",
               width: 300, height: 520, attrs: {}

  def html
    panel("Watchlist", search, Parts::Panel.toolbar(Parts::Tabs.html(tabs: lists, active: list, label: "List")),
          Parts::Panel.columns([ { label: "Market", width: 120 }, { label: "" },
                                 { label: "Last · 24h", width: 100, align: "end" } ]),
          body)
  end

  private

  def search
    el("div", { class: "ob-watchlist__search" },
       el("label", { class: "ob-search" }, Icons.icon(:search, 14),
          el("input", { type: "search", class: "ob-search__input", placeholder: "Search markets", value: query.presence,
                        "aria-label": "Search markets" })),
       el("button", { type: "button", class: "ob-icon-button ob-watchlist__add", title: "Add markets",
                      "aria-label": "Add markets" }, Icons.icon(:plus, 14)))
  end

  def shown
    needle = query.strip.downcase
    needle.empty? ? rows : rows.select { |row| "#{row[:symbol]} #{row[:name]}".downcase.include?(needle) }
  end

  def body
    return el("p", { class: "ob-empty" }, "No markets match “#{query}”.") if shown.empty?

    el("ul", { class: "ob-watchlist__rows", role: "listbox", "aria-label": "Markets" },
       shown.map { |row| Parts::WatchlistRow.html(row.merge(selected: row[:symbol] == selected)) })
  end
end
