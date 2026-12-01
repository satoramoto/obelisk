# The header on every widget (Figma: Panel Header). The link group dot is IBKR's: widgets that share a
# colour follow one selected market; none leaves the widget on its own.
class Parts::PanelHeader < Part
  LINKS = %w[none amber cyan violet lime].freeze

  props :title, link: "none", symbol: nil

  def html
    el("header", { class: "ob-panel-header" },
       el("span", { class: "ob-panel-header__drag", title: "Drag to move (Edit layout)" }, Icons.icon(:drag)),
       dot, el("h2", { class: "ob-panel-header__title" }, title), chip, el("span", { class: "ob-spacer" }),
       el("span", { class: "ob-panel-header__action", title: "Expand" }, Icons.icon(:expand, 16, "Expand")),
       el("span", { class: "ob-panel-header__action", title: "More" }, Icons.icon(:more, 16, "More")))
  end

  private

  def dot
    linked = link != "none"
    el("span", { class: "ob-link-dot", "data-link": link, role: "img",
                 "aria-label": linked ? "Link group #{link}" : "Not linked",
                 title: linked ? "Link group: #{link}" : "Not linked" })
  end

  def chip
    el("span", { class: "ob-symbol-chip ob-num" }, symbol, Icons.icon(:chevron, 12)) unless symbol.nil?
  end
end
