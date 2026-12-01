# A print in Recent Trades (Figma: Trade Row): price toned by the taker's side, size, venue, time. A
# large print gets its side's subtle fill.
class Parts::TradeRow < Part
  props :side, :price, :size, :venue, :time, large: false, decimals: 2

  def html
    el("div", { class: "ob-trade-row ob-num", "data-side": side, "data-large": large ? "true" : nil, role: "row" },
       el("span", { class: "ob-trade-row__price", role: "cell" }, Format.price(price, decimals)),
       el("span", { class: "ob-trade-row__size", role: "cell" }, Format.size(size)),
       el("span", { class: "ob-spacer" }), Parts::VenueTag.html(venue: venue),
       el("span", { class: "ob-trade-row__time", role: "cell" }, time))
  end
end
