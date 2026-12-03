# Widget/Edge: one coin on every exchange's dollar market, side by side in USD, and the best route at
# each size: buy that many dollars of it on one exchange, walking its asks, and sell the same coins on
# another, walking its bids. Gross is before fees; net takes off both legs' taker fees, as the person
# set them (config/fees.yml). Read-only: it shows the edge, it trades nothing.
class Widgets::EdgeLadder < Widget
  props :symbol, :venues, :routes, sizes: [ 1000, 5000, 25_000, 100_000 ], size: 1000, decimals: 4, link: "amber",
                                   width: 1268, height: 470, attrs: {}

  def html
    panel("Edge", toolbar, columns, el("div", { class: "ob-edge__venues", role: "rowgroup" }, venues.map do |v|
      venue(v)
    end),
          route, by_size)
  end

  private

  def toolbar
    Parts::Panel.toolbar(Parts::Tabs.html(tabs: sizes.map do |s|
      Format.dollars(s)
    end, active: Format.dollars(size), label: "Size"),
                         el("span", { class: "ob-spacer" }),
                         el("span", { class: "ob-toolbar__note" }, "USD · walked through each book · net of your fees"))
  end

  def columns
    Parts::Panel.columns([ { label: "Venue", width: 90 }, { label: "Bid", width: 90, align: "end" },
                           { label: "Ask", width: 90, align: "end" }, { label: "Spread", width: 70, align: "end" },
                           { label: "" }, { label: "Depth ±1% bid / ask", width: 140, align: "end" } ])
  end

  def best_bid = venues.map { |v| v[:bid] }.max
  def best_ask = venues.map { |v| v[:ask] }.min

  def venue(venue)
    el("div", { class: "ob-edge__venue ob-num", role: "row" },
       el("span", { class: "ob-edge__name", role: "cell" }, tag(venue[:venue]), quote_note(venue)),
       *prices(venue), el("span", { class: "ob-spacer" }), depth(venue))
  end

  # Its bid and ask, each coloured when it is the best across venues, and its spread.
  def prices(venue)
    [ quoted(venue[:bid], venue[:bid] == best_bid && " ob-up"),
      quoted(venue[:ask], venue[:ask] == best_ask && " ob-down"),
      el("span", { class: "ob-edge__spread", role: "cell" }, Format.bps(venue[:spread_bps]).sub("+", "")) ]
  end

  def depth(venue)
    el("span", { class: "ob-edge__depth", role: "cell" },
       "#{Format.dollars(venue[:bid_depth])} / #{Format.dollars(venue[:ask_depth])}")
  end

  # A bid or ask, in the up or down colour when it is the best across venues.
  def quoted(price, best)
    el("span", { class: "ob-edge__price#{best || ""}", role: "cell" }, Format.price(price, decimals))
  end

  def quote_note(venue)
    quote = venue[:quote]
    return if quote == "USD"

    title = venue[:par] ? "#{quote} taken at par: watch #{quote}-USD for its rate" : "#{quote} at its USD rate"
    el("span", { class: "ob-edge__quote", title: title }, venue[:par] ? "#{quote}≈" : quote)
  end

  def tag(venue) = Parts::VenueTag.html(venue: venue)

  def route_at(dollars) = routes.find { |route| route[:size] == dollars }

  def route
    chosen = route_at(size)
    el("div", { class: "ob-edge__route" }, chosen ? legs(chosen) : el("span", { class: "ob-muted" }, missing))
  end

  def missing
    return "Watch #{symbol} on two or more exchanges to compare them." if venues.size < 2

    "No two books are deep enough for #{Format.dollars(size)}."
  end

  def legs(chosen)
    [ el("span", { class: "ob-edge__legs" }, "Buy ", tag(chosen[:buy]), " sell ", tag(chosen[:sell]),
         " · #{Format.dollars(chosen[:size])}"),
      el("span", { class: "ob-spacer" }),
      el("span", { class: "ob-edge__figure" }, el("span", { class: "ob-muted" }, "Gross "), gross(chosen)),
      el("span", { class: "ob-edge__figure ob-edge__figure--net" }, el("span", { class: "ob-muted" }, "Net "),
         net(chosen[:net_bps])) ]
  end

  def gross(route)
    el("span", { class: "ob-num ob-#{route[:gross_bps].positive? ? "up" : "down"}" }, Format.bps(route[:gross_bps]))
  end

  def net(value)
    return el("span", { class: "ob-muted" }, "fee not set") if value.nil?

    el("span", { class: "ob-num ob-#{value.positive? ? "up" : "down"}" }, Format.bps(value))
  end

  def by_size
    el("ol", { class: "ob-edge__sizes", "aria-label": "Best route by size" }, sizes.map do |each|
      el("li", { class: "ob-edge__size ob-num", "aria-current": each == size ? "true" : nil },
         el("span", { class: "ob-edge__size-label" }, Format.dollars(each)), size_route(route_at(each)))
    end)
  end

  def size_route(route)
    return el("span", { class: "ob-muted" }, "too shallow") unless route

    [ el("span", { class: "ob-edge__size-legs" }, "#{route[:buy]} → #{route[:sell]}"),
      el("span", { class: "ob-#{route[:gross_bps].positive? ? "up" : "down"}" }, Format.bps(route[:gross_bps])),
      net(route[:net_bps]) ]
  end
end
