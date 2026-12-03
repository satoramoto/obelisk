# Widget/Order Book (L2). Aggregated merges price levels from every venue; the tabs switch to one.
# Depth bars show cumulative size; the footer shows each venue's share of the visible depth.
class Widgets::OrderBook < Widget
  VENUE_COLOR = { "CB" => "amber", "KR" => "violet", "CDC" => "cyan", "GT" => "lime" }.freeze
  VENUES = Parts::VenueTag::VENUES

  props :symbol, :base, :quote, :asks, :bids, :last, :last_change, :step,
        mix: nil, source: "Aggregated", link: "amber", width: 320, height: 520, decimals: 2, attrs: {}

  # Cumulative size from the spread outward, for levels listed spread-first.
  def self.cumulative(levels)
    sum = 0
    levels.map { |(_, size)| sum += size }
  end

  def html
    panel("Order Book", toolbar, columns, side("ask", "Asks", asks, ask_totals), spread,
          side("bid", "Bids", bids, bid_totals), footer)
  end

  private

  def ask_totals = @ask_totals ||= self.class.cumulative(asks.reverse).reverse
  def bid_totals = @bid_totals ||= self.class.cumulative(bids)
  def deepest = @deepest ||= [ *ask_totals, *bid_totals ].max

  def toolbar
    Parts::Panel.toolbar(Parts::Tabs.html(tabs: [ "Aggregated", *VENUES ], active: source, label: "Venue"),
                         el("span", { class: "ob-spacer" }),
                         el("button", { type: "button", class: "ob-select ob-num", "aria-label": "Price grouping" },
                            Format.price(step, 2), Icons.icon(:chevron, 12)))
  end

  def columns
    Parts::Panel.columns([ { label: "Price #{quote}", width: 100 }, { label: "Size #{base}", width: 90, align: "end" },
                           { label: "" }, { label: "Total", width: 90, align: "end" } ])
  end

  def side(name, label, levels, totals)
    el("div", { class: "ob-order-book__side", role: "rowgroup", "aria-label": label },
       levels.each_with_index.map do |(price, size), i|
         Parts::BookRow.html(side: name, price: price, size: size, total: totals[i], depth: totals[i].fdiv(deepest),
                             decimals: decimals)
       end)
  end

  def spread
    el("div", { class: "ob-order-book__spread" },
       el("span", { class: "ob-order-book__last ob-num ob-#{Format.direction(last_change)}" }, last_price),
       el("span", { class: "ob-spacer" }), el("span", { class: "ob-order-book__spread-size ob-num" }, "Spread #{gap}"))
  end

  # The best ask less the best bid; a dash while a side is empty. Below zero when venues cross.
  def gap = asks.any? && bids.any? ? Format.price(asks.last[0] - bids.first[0], decimals) : "—"
  def last_price = last ? Format.price(last, decimals) : "—"

  def footer
    return el("div", { class: "ob-spacer" }) unless source == "Aggregated" && mix

    el("footer", { class: "ob-venue-mix" },
       el("div", { class: "ob-venue-mix__bar" }, VENUES.map do |venue|
         el("span", { class: "ob-venue-mix__part", "data-link": VENUE_COLOR[venue],
                      style: "flex-grow: #{share(venue)}" })
       end),
       el("div", { class: "ob-venue-mix__legend" }, VENUES.map { |venue| mix_item(venue) },
          el("span", { class: "ob-muted" }, "of visible depth")))
  end

  def mix_item(venue)
    el("span", { class: "ob-venue-mix__item ob-num" },
       el("span", { class: "ob-venue-mix__dot", "data-link": VENUE_COLOR[venue] }), "#{venue} #{share(venue)}%")
  end

  def share(venue) = number(mix[venue.to_sym] || 0)
end
