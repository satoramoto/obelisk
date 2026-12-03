# Widget/Pair Browser: every pair Coinbase, Kraken and Crypto.com list, to pick the ones the feeds
# watch. Each row names the venues that list the pair and a Watch toggle; nothing is streamed until a
# pair is watched. The rows come already searched and trimmed (PairCatalog); `note` says how many
# there are in all.
class Widgets::PairBrowser < Widget
  props :rows, query: "", quote: "USD", quotes: %w[USD USDC USDT EUR BTC All], note: nil, width: 560, height: 640,
               attrs: {}

  NONE = "No pairs listed yet: the feeds read each exchange’s catalog when they start.".freeze

  def html
    panel("Add markets", search, toolbar,
          Parts::Panel.columns([ { label: "Pair", width: 160 }, { label: "" }, { label: "Venues", width: 110 },
                                 { label: "", width: 84 } ]),
          body, actions: false)
  end

  private

  def search
    el("div", { class: "ob-watchlist__search" },
       el("label", { class: "ob-search" }, Icons.icon(:search, 14),
          el("input", { type: "search", class: "ob-search__input", placeholder: "Search pairs", value: query.presence,
                        "aria-label": "Search pairs" })),
       el("button", { type: "button", class: "ob-pair-browser__done" }, "Done"))
  end

  def toolbar
    Parts::Panel.toolbar(Parts::Tabs.html(tabs: quotes, active: quote, label: "Quote"),
                         el("span", { class: "ob-spacer" }), note && el("span", { class: "ob-toolbar__note" }, note))
  end

  def body
    return el("ul", { class: "ob-pair-browser__rows", "aria-label": "Pairs" }, rows.map { |row| row(row) }) if rows.any?

    el("p", { class: "ob-empty" }, query.present? ? "No pairs match “#{query}”." : NONE)
  end

  def row(row)
    el("li", { class: "ob-pair-row", "data-pair": row[:symbol] },
       el("span", { class: "ob-watchlist-row__avatar", "aria-hidden": "true" }, row[:symbol][0]),
       el("span", { class: "ob-watchlist-row__name" },
          el("span", { class: "ob-watchlist-row__symbol" }, row[:symbol]),
          el("span", { class: "ob-watchlist-row__asset" }, row[:name])),
       el("span", { class: "ob-spacer" }), venues(row[:venues]), toggle(row[:symbol], row[:watched]))
  end

  def venues(codes)
    el("span", { class: "ob-pair-row__venues" }, codes.map { |venue| Parts::VenueTag.html(venue: venue) })
  end

  def toggle(symbol, watched)
    el("button", { type: "button", class: "ob-pair-row__watch", "aria-pressed": watched.to_s,
                   "aria-label": "#{watched ? "Stop watching" : "Watch"} #{symbol}" }, watched ? "Watching" : "Watch")
  end
end
