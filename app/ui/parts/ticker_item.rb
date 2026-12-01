# One market in the Market Strip (Figma: Ticker Item): symbol and change over the last price.
class Parts::TickerItem < Part
  props :symbol, :last, :change, decimals: 2, attrs: {}

  def html
    el("div", { class: "ob-ticker-item", **attrs },
       el("div", { class: "ob-ticker-item__top" },
          el("span", { class: "ob-ticker-item__symbol" }, symbol),
          el("span", { class: "ob-num ob-#{Format.direction(change)}" }, Format.percent(change))),
       el("span", { class: "ob-ticker-item__last ob-num" }, Format.price(last, decimals)))
  end
end
