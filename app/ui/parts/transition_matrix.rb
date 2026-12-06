class Parts::TransitionMatrix < Part
  props :rows, current: nil

  def self.probability(value) = value.nil? ? "—" : "#{Format.fixed(value * 100, 1)}%"

  def html
    el("table", { class: "ob-transition-matrix", "aria-label": "Markov transition probabilities" },
       headings, el("tbody", {}, rows.map { |row| row(row) }))
  end

  private

  def headings
    el("thead", {}, el("tr", {}, el("th", { scope: "col" }, "From ↓ / Next →"),
                       Parts::StateTag::NAMES.keys.map do |state|
                         el("th", { scope: "col" }, Parts::StateTag.html(state: state))
                       end))
  end

  def row(row)
    el("tr", { "data-current": (row[:state] == current).to_s },
       el("th", { scope: "row" }, Parts::StateTag.html(state: row[:state]),
          el("small", {}, "#{row[:count]} transitions")), row[:cells].map { |cell| cell(cell) })
  end

  def cell(cell)
    el("td", { style: "--probability: #{((cell[:probability] || 0) * 35).round}%" },
       el("strong", { class: "ob-num" }, self.class.probability(cell[:probability])),
       el("small", {}, "#{cell[:count]} observed"))
  end
end
