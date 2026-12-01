# Widget/Positions & Balances: the reserved slot for account data. v1 draws a skeleton under a
# read-only notice; v2 binds it to authenticated venue accounts.
class Widgets::PositionsBalances < Widget
  TABS = [ "Positions", "Open Orders", "Fills", "Balances" ].freeze
  COLUMNS = [
    { label: "Market", width: 90 }, { label: "Side", width: 50 }, { label: "Size", width: 80 },
    { label: "Entry", width: 90 }, { label: "Mark", width: 90 }, { label: "" },
    { label: "uPnL", width: 80, align: "end" }
  ].freeze
  NOTICE = "Connect exchange API keys in v2 to see positions, orders and balances.".freeze
  SKELETON = [ 70, 30, 60, 70, 70, 60 ].freeze

  props tab: "Positions", width: 560, height: 240, attrs: {}

  def self.v2_badge
    Markup.el("span", { class: "ob-v2-badge", title: "Arrives in v2" }, Icons.icon(:lock, 12), "v2")
  end

  def html
    panel("Positions & Balances", toolbar, Parts::Panel.columns(COLUMNS), locked, link: "none")
  end

  private

  def toolbar
    Parts::Panel.toolbar(Parts::Tabs.html(tabs: TABS, active: tab, label: "Account"),
                         el("span", { class: "ob-spacer" }),
                         self.class.v2_badge)
  end

  def locked
    el("div", { class: "ob-locked" },
       el("div", { class: "ob-skeleton", "aria-hidden": "true" }, Array.new(4) { skeleton_row }),
       el("div", { class: "ob-locked__message", role: "note" }, Icons.icon(:lock, 18),
          el("p", { class: "ob-locked__title" }, "Read-only mode"),
          el("p", { class: "ob-locked__body" }, NOTICE)))
  end

  def skeleton_row
    el("div", { class: "ob-skeleton__row" }, SKELETON.map do |w|
      el("span", { class: "ob-skeleton__bar", style: "width: #{w}px" })
    end)
  end
end
