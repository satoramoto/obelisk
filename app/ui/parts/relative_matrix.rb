class Parts::RelativeMatrix < Part
  props :symbols, :matrix, :asset, :benchmark

  def html
    el("div", { class: "ob-relative-matrix__scroll" },
       el("table", { class: "ob-relative-matrix ob-num", "aria-label": "Latest relative returns in log basis points" },
          headings, el("tbody", {}, matrix.map { |row| row(row) })))
  end

  private

  def headings
    el("thead", {}, el("tr", {}, el("th", { scope: "col" }, "Row / column"),
                       symbols.map { |symbol| el("th", { scope: "col" }, symbol) }))
  end

  def row(row)
    el("tr", {}, el("th", { scope: "row" }, row[:symbol]), row[:cells].map do |cell|
      label = row[:symbol] == cell[:benchmark] ? "·" : bps(cell)
      el("td", {}, el("button", cell_attributes(row[:symbol], cell), label))
    end)
  end

  def cell_attributes(symbol, cell)
    { type: "button", class: "ob-relative-matrix__cell", disabled: symbol == cell[:benchmark],
      "data-tone": tone(cell[:return_bps]), "data-markov-asset": symbol, "data-markov-benchmark": cell[:benchmark],
      "aria-pressed": (asset == symbol && benchmark == cell[:benchmark]).to_s,
      "aria-label": "#{symbol} versus #{cell[:benchmark]}: #{cell[:return_bps] ? "#{bps(cell)} log bp" : "missing"}" }
  end

  def tone(value) = value.nil? || value.zero? ? "flat" : Format.direction(value)
  def bps(cell) = cell[:return_bps].nil? ? "—" : Format.bps(cell[:return_bps]).delete_suffix(" bp")
end
