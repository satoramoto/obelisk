# The menu a widget's More opens (panelMenuView in ui/src/parts/PanelHeader): the widget's market, its
# link group, and Expand or Restore. Drawn only while open; Parts::PanelHeader places it.
class Parts::PanelMenu < Part
  props :title, link: "none", symbol: nil, expanded: false, markets: [], linkable: false

  def html
    el("div", { class: "ob-panel-menu", role: "menu", "aria-label": "#{title} menu" },
       market_list, links, expand)
  end

  private

  def market_list
    return if markets.empty?

    [ label("Market"), el("div", { class: "ob-panel-menu__markets" }, markets.map do |market|
      el("button", { type: "button", class: "ob-panel-menu__market ob-num", role: "menuitemradio",
                     "aria-checked": (market == symbol).to_s, "data-symbol": market }, market)
    end) ]
  end

  def links
    return unless linkable

    [ label("Link group"), el("div", { class: "ob-panel-menu__links" }, Parts::PanelHeader::LINKS.map do |group|
      name = Parts::PanelHeader.link_label(group)
      el("button", { type: "button", class: "ob-panel-menu__link", role: "menuitemradio",
                     "aria-checked": (group == link).to_s, "data-link": group, title: name, "aria-label": name })
    end) ]
  end

  def expand
    el("button", { type: "button", class: "ob-panel-menu__item", role: "menuitem", "data-command": "expand" },
       Icons.icon(expanded ? :collapse : :expand, 14), expanded ? "Restore" : "Expand")
  end

  def label(text) = el("span", { class: "ob-panel-menu__label" }, text)
end
