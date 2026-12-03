# The header on every widget (Figma: Panel Header). The link group dot is IBKR's: widgets that share a
# colour follow one selected market; none leaves the widget on its own.
#
# Expand fills the Desk with the widget; expanded, it reads Restore. More, or the symbol chip, opens the
# widget's menu (Parts::PanelMenu) under the header. The Desk keeps both in the address (Desk::State).
class Parts::PanelHeader < Part
  LINKS = %w[none amber cyan violet lime].freeze

  props :title, link: "none", symbol: nil, expanded: false, menu: nil, actions: true

  def self.link_label(link) = link == "none" ? "Not linked" : "Link group: #{link}"

  def html
    el("header", { class: "ob-panel-header" },
       el("span", { class: "ob-panel-header__drag", title: "Drag to move (Edit layout)" }, Icons.icon(:drag)),
       dot, el("h2", { class: "ob-panel-header__title" }, title), chip, el("span", { class: "ob-spacer" }),
       actions && [ expand, more ], actions && open? && Parts::PanelMenu.html(menu_props))
  end

  private

  def open? = !menu.nil?

  def dot
    el("span", { class: "ob-link-dot", "data-link": link, role: "img",
                 "aria-label": link == "none" ? "Not linked" : "Link group #{link}",
                 title: self.class.link_label(link) })
  end

  def chip
    return if symbol.nil?

    el("button", { type: "button", class: "ob-symbol-chip ob-num", **toggle, title: "Change market" },
       symbol, Icons.icon(:chevron, 12))
  end

  def expand
    label = expanded ? "Restore" : "Expand"
    el("button", { type: "button", class: "ob-panel-header__action", "data-command": "expand",
                   "aria-pressed": expanded.to_s, title: label },
       Icons.icon(expanded ? :collapse : :expand, 16, label))
  end

  def more
    el("button", { type: "button", class: "ob-panel-header__action", **toggle, title: "More" },
       Icons.icon(:more, 16, "More"))
  end

  def toggle = { "data-command": "menu", "aria-haspopup": "menu", "aria-expanded": open?.to_s }

  def menu_props = { title: title, link: link, symbol: symbol, expanded: expanded, **menu }
end
