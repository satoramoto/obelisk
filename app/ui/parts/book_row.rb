# A price level in the Order Book (Figma: Book Row). The depth bar behind it is the level's cumulative
# size against the deepest level shown, drawn from the right.
class Parts::BookRow < Part
  props :side, :price, :size, :total, :depth, decimals: 2

  def html
    el("div", { class: "ob-book-row ob-num", "data-side": side, role: "row", style: bar },
       cell("price", Format.price(price, decimals)), cell("size", Format.size(size)),
       el("span", { class: "ob-spacer" }), cell("total", Format.size(total)))
  end

  private

  def bar = vars(depth: "#{Format.fixed(depth.clamp(0, 1) * 100, 1)}%")

  def cell(name, text) = el("span", { class: "ob-book-row__#{name}", role: "cell" }, text)
end
