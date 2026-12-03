# Widget/Lean: which way each exchange's book for the coin leans (Arbitrage::Lean), and which exchange
# moves first (Arbitrage::LeadLag). The bar grows right, in the up colour, for a book heavy with bids.
class Widgets::BookLean < Widget
  props :symbol, :rows, :leads, band: "50bp", bands: %w[10bp 50bp 1%], link: "amber", width: 320, height: 380,
                                attrs: {}

  def self.lead_text(lead)
    r = "r #{Format.fixed(lead[:correlation], 2)}"
    return "#{lead[:leader]} and #{lead[:follower]} move together · #{r}" if lead[:lag_seconds].zero?

    "#{lead[:leader]} leads #{lead[:follower]} by #{lead[:lag_seconds]}s · #{r}"
  end

  def html
    panel("Lean", Parts::Panel.toolbar(Parts::Tabs.html(tabs: bands, active: band, label: "Band"),
                                       el("span", { class: "ob-spacer" }),
                                       el("span", { class: "ob-toolbar__note" }, "bids vs asks")),
          Parts::Panel.columns([ { label: "Venue", width: 40 }, { label: "Asks ← → Bids", width: 150 }, { label: "" },
                                 { label: "Micro", width: 70, align: "end" } ]),
          el("div", { class: "ob-lean__rows", role: "rowgroup" }, rows.map { |row| row(row) }), footer)
  end

  private

  def row(row)
    micro = row[:microprice_bps]
    el("div", { class: "ob-lean__row ob-num", role: "row" },
       el("span", { class: "ob-lean__venue", role: "cell" }, Parts::VenueTag.html(venue: row[:venue])),
       meter(row[:imbalance]),
       el("span", { class: "ob-spacer" }),
       el("span", { class: "ob-lean__micro ob-#{micro.negative? ? "down" : "up"}", role: "cell" }, Format.bps(micro)))
  end

  def meter(imbalance)
    lean = imbalance || 0
    title = imbalance.nil? ? "nothing in the band" : "imbalance #{Format.fixed(lean, 2)}"
    el("span", { class: "ob-lean__meter", role: "cell", title: title },
       el("span", { class: "ob-lean__bar", "data-side": lean.negative? ? "ask" : "bid",
                    style: "--lean: #{Format.fixed(lean.abs * 50, 1)}%" }),
       el("span", { class: "ob-lean__value ob-#{lean.negative? ? "down" : "up"}" }, value(imbalance)))
  end

  def value(imbalance)
    return "—" if imbalance.nil?

    (imbalance.positive? ? "+" : "") + Format.fixed(imbalance, 2).sub("-", "−")
  end

  def footer
    list = if leads.empty?
             el("p", { class: "ob-empty" }, "Not enough quotes side by side yet.")
           else
             el("ul", { class: "ob-lean__lead-list" }, leads.map do |lead|
               el("li", { class: "ob-lean__lead ob-num" }, self.class.lead_text(lead))
             end)
           end
    el("footer", { class: "ob-lean__leads" }, el("span", { class: "ob-muted" }, "Who moves first · last 15 min"), list)
  end
end
