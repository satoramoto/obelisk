# A row of tabs (Figma: Tab, State=Active|Inactive): intervals, venues, layouts, list filters.
class Parts::Tabs < Part
  props :tabs, :label, active: nil

  def self.tab(label, active)
    Markup.el("button", { type: "button", class: "ob-tab", role: "tab", "aria-selected": active.to_s }, label)
  end

  def html
    el("div", { class: "ob-tabs", role: "tablist", "aria-label": label }, tabs.map do |tab|
      self.class.tab(tab, tab == active)
    end)
  end
end
