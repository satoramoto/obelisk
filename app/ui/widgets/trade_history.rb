# Private history, with exact strings throughout. This is the Storybook TradeHistory twin.
class Widgets::TradeHistory < Widget
  STATES = { "not_connected" => "Not connected", "ready" => "Waiting for first import",
             "syncing" => "Importing history…",
             "complete" => "Up to date", "failed" => "Import needs attention" }.freeze
  COLUMNS = [ "Time (UTC)", "Asset / value currency", "Side / status", "Quantity", "Price", "Fee", "Value" ].freeze
  HISTORY_NOTE = "Imports on launch and every 5 minutes. " \
                 "Saved history stays available if an exchange is offline.".freeze
  VALUE_NOTE = "Fill value = quantity × price before fees, calculated by Obelisk. Coinbase app value is its reported " \
               "native amount. — means the source did not report a price or fee; 0 is a reported zero. " \
               "Regular app purchases are not included in cost basis.".freeze
  SETUP_NOTE = "Connect a read-only Coinbase CDP key for Advanced Trade and regular app purchases, or a Kraken key " \
               "with Query Trades permission. Store keys in the Obelisk macOS Keychain entries, " \
               "then restart the app. " \
               "Trading and transfers stay disabled.".freeze

  props :rows, :accounts, total: nil, page: 1, pages: 1, venue: "All", side: "All", query: "",
                          width: 1400, height: 800, attrs: {}

  def html
    panel("Buy & sell history", toolbar,
          el("div", { class: "ob-history__body" }, connections, note(HISTORY_NOTE),
             !connected? && el("p", { class: "ob-history__setup" }, SETUP_NOTE),
             rows.any? ? history_table : empty, footer, note(VALUE_NOTE)))
  end

  private

  def connected? = accounts.any? { |account| account[:state] != "not_connected" }
  def note(text) = el("p", { class: "ob-history__note" }, text)

  def toolbar
    Parts::Panel.toolbar(Parts::Tabs.html(tabs: %w[All CB KR], active: venue, label: "Venue"),
                         Parts::Tabs.html(tabs: %w[All Buy Sell], active: side, label: "Side"),
                         el("span", { class: "ob-spacer" }),
                         el("label", { class: "ob-search" }, el("span", {}, "Currency"),
                            el("input", { class: "ob-search__input", type: "search", placeholder: "BTC, ETH, USD…",
                                          value: query, maxlength: 40, "aria-label": "Search history by currency" })))
  end

  def last_sync(account)
    account[:last_sync] ? "Last complete import #{account[:last_sync]} UTC" : "No complete import yet"
  end

  def connection_state(account) = STATES.fetch(account[:state], account[:state])

  def connection_error(account)
    account[:error] && el("p", { class: "ob-history__error", role: "status" }, account[:error])
  end

  def connections
    el("div", { class: "ob-history__accounts", "aria-label": "History connections" }, accounts.map do |account|
      el("section", { class: "ob-history__account", "data-state": account[:state], "aria-label": account[:name] },
         el("h2", {}, Parts::VenueTag.html(venue: account[:venue]), account[:name]),
         el("p", { class: "ob-history__state" }, connection_state(account)),
         el("p", {}, last_sync(account)),
         connection_error(account))
    end)
  end

  def history_table
    el("div", { class: "ob-history__scroll", tabindex: 0, role: "region",
                "aria-label": "Scrollable buy and sell history" },
       el("table", { class: "ob-history__table", "aria-label": "Private buy and sell history" },
          el("thead", {}, el("tr", {}, COLUMNS.map { |label| el("th", { scope: "col" }, label) })),
          el("tbody", {}, rows.map { |row| history_row(row) })))
  end

  def history_row(row)
    el("tr", { "data-history-id": row[:id] }, el("td", { class: "ob-history__time ob-num" }, row[:at]),
       el("th", { scope: "row" }, el("span", {}, row[:base], " / ", row[:quote]),
          el("small", {}, Parts::VenueTag.html(venue: row[:venue]), row[:source])),
       trade_side(row), amounts(row))
  end

  def trade_side(row)
    buying = row[:side] == "buy"
    el("td", {}, el("span", { class: buying ? "ob-up" : "ob-down" }, buying ? "Buy" : "Sell"),
       el("small", {}, row[:status]))
  end

  def amounts(row)
    [ amount(row[:quantity], row[:base]), amount(row[:price], row[:quote]), amount(row[:fee], row[:fee_currency]),
      amount(row[:value], row[:quote], value_note(row)) ]
  end

  def value_note(row)
    row[:value_kind] == "reported" ? "Reported by Coinbase" : "Calculated · before fees"
  end

  def amount(value, currency, note = nil)
    el("td", { class: "ob-history__amount" }, el("span", { class: "ob-num" }, value.nil? ? "—" : value),
       !value.nil? && el("small", {}, currency), note && el("small", {}, note))
  end

  def empty_message
    return "Try another currency or filter. Your first import may still be running." if connected?

    "Connect an exchange to bring your own purchases and sales into the Desk."
  end

  def empty
    el("div", { class: "ob-history__empty", role: "status" },
       el("h2", {}, connected? ? "No buys or sells to show" : "Your history starts here"),
       el("p", {}, empty_message))
  end

  def record_count = total || rows.length

  def footer
    el("footer", { class: "ob-history__footer" }, el("span", {}, "#{record_count} records · Page #{page} of #{pages}"),
       el("div", {}, el("button", { type: "button", class: "ob-tab", "data-history-page": page - 1,
                                    disabled: page <= 1 }, "Previous"),
          el("button", { type: "button", class: "ob-tab", "data-history-page": page + 1,
                         disabled: page >= pages }, "Next")))
  end
end
