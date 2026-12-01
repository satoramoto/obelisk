# A market in the Watchlist (Figma: Watchlist Row): initial, symbol and name, a sparkline, last and
# change. The selected row has bg/hover and an accent bar on its left edge.
class Parts::WatchlistRow < Part
  props :symbol, :name, :last, :change, :spark, decimals: 2, selected: false

  def html
    el("li", { class: "ob-watchlist-row", "aria-selected": selected.to_s, role: "option" },
       el("span", { class: "ob-watchlist-row__avatar", "aria-hidden": "true" }, symbol[0]),
       el("span", { class: "ob-watchlist-row__name" },
          el("span", { class: "ob-watchlist-row__symbol" }, symbol),
          el("span", { class: "ob-watchlist-row__asset" }, name)),
       el("span", { class: "ob-spacer" }), Parts::Sparkline.html(points: spark), quote)
  end

  private

  def quote
    el("span", { class: "ob-watchlist-row__quote ob-num" },
       el("span", { class: "ob-watchlist-row__last" }, Format.price(last, decimals)),
       el("span", { class: "ob-watchlist-row__change ob-#{Format.direction(change)}" }, Format.percent(change)))
  end
end
