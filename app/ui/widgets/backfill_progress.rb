class Widgets::BackfillProgress < Widget
  props :markets, :hours, open: false

  def html
    el("details", { class: "ob-backfill", open: open },
       el("summary", { class: "ob-button ob-backfill__trigger" }, "Backfill",
          el("span", { class: "ob-num ob-backfill__count" }, "#{complete}/#{markets.size}"), Icons.icon(:chevron, 14)),
       el("section", { class: "ob-backfill__panel", "aria-label": "Trade backfill" },
          overview, priority, table))
  end

  private

  def complete = markets.count { |row| row[:state] == "complete" }

  def progress_label
    stopped = markets.count { |row| row[:state] == "stopped" }
    "#{complete} / #{markets.size} markets complete · #{stopped} stopped"
  end

  def overview
    el("div", { class: "ob-backfill__overview" },
       el("div", { class: "ob-backfill__line" }, el("h2", {}, "Trade backfill"), "#{hours} hour window"),
       el("div", {}, progress_label),
       el("progress", { value: complete, max: [ markets.size, 1 ].max, "aria-label": "Markets complete" }),
       markets.empty? && el("p", {}, "No backfill has run yet."))
  end

  def queued_pairs = markets.select { |row| row[:state] == "queued" }.pluck(:pair).uniq.sort

  def priority
    pairs = queued_pairs
    return if pairs.empty?

    el("div", { class: "ob-backfill__priority" },
       el("form", {}, el("label", { for: "backfill-pair" }, "Prioritize pair"),
          el("select", { id: "backfill-pair", name: "pair", required: true },
             el("option", { value: "" }, "Select a pair"),
             pairs.map { |pair| el("option", { value: pair }, pair) }),
          el("button", { type: "submit", class: "ob-button" }, "Move to front")),
       el("p", {}, "Moves queued markets to the front of their venue’s queue. Active reads continue."),
       el("p", { id: "backfill-feedback", role: "status" }))
  end

  def table
    positions = Hash.new(0)
    el("table", { "aria-label": "Backfill by market" },
       el("thead", {}, el("tr", {}, %w[Market Status Trades Minutes Action].map { |text| el("th", {}, text) })),
       el("tbody", {}, markets.map do |row|
         position = row[:state] == "queued" ? (positions[row[:venue]] += 1) : nil
         market_row(row, position)
       end))
  end

  def market_row(row, position)
    el("tr", { "data-state": row[:state] },
       el("th", { scope: "row" }, row[:pair],
          el("span", { class: "ob-backfill__detail" }, Parts::VenueTag::NAMES.fetch(row[:venue]))),
       status_cell(row, position),
       el("td", { class: "ob-num" }, row[:trades]&.to_fs(:delimited) || "—"),
       el("td", { class: "ob-num" }, row[:minutes]&.to_fs(:delimited) || "—"),
       el("td", {}, queue_button(row, position)))
  end

  def status_cell(row, position)
    el("td", {}, el("span", { class: "ob-backfill__state" },
                    "#{row[:state].capitalize}#{position && " · ##{position}"}"),
       el("span", { class: "ob-backfill__detail" }, row[:error]))
  end

  def queue_button(row, position)
    return unless position && position > 1

    el("form", {}, el("button", { type: "submit", class: "ob-button", name: "market",
                                  value: "#{row[:venue]}:#{row[:pair]}" }, "Prioritize"))
  end
end
