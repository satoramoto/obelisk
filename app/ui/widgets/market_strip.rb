# Widget/Market Strip: pinned markets across the top (Coinbase Advanced's strip). A click loads the
# market into the amber link group; overflow scrolls sideways.
class Widgets::MarketStrip < Widget
  props :markets, live: true, width: nil

  def html
    el("nav", { class: "ob-market-strip", "aria-label": "Pinned markets", style: width && "width: #{number(width)}px" },
       el("div", { class: "ob-market-strip__lead" },
          el("span", { class: "ob-market-strip__dot", "data-live": live.to_s }), "Markets"),
       el("div", { class: "ob-market-strip__items" }, markets.map { |market| Parts::TickerItem.html(market) }))
  end
end
