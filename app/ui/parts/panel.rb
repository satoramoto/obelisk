# A widget's frame (every Widget/* in Figma): a panel with its header, then the widget's body.
# `reserved` is the v2 slot drawn in v1 (Order Ticket). `attrs` are the Desk's own (an id, what its
# controller reads) and come after the part's, so the goldens do not see them.
class Parts::Panel < Part
  HEADER = %i[title link symbol expanded menu actions].freeze

  props :title, link: "none", symbol: nil, expanded: false, menu: nil, actions: true,
                width: nil, height: nil, reserved: false, label: nil, attrs: {}

  # The strip under a header: tabs on the left, a control or a note on the right.
  def self.toolbar(*children) = Markup.el("div", { class: "ob-toolbar" }, children)

  # Column headings over a list of rows; each takes its width and alignment from `cols`.
  def self.columns(cols)
    Markup.el("div", { class: "ob-columns", role: "row" }, cols.map do |col|
      next Markup.el("span", { class: "ob-spacer" }) if col[:width].nil?

      Markup.el("span", { class: "ob-columns__cell", role: "columnheader", "data-align": col[:align],
                          style: "width: #{col[:width]}px" }, col[:label])
    end)
  end

  def html(*body)
    el("section", { class: cx("ob-panel", reserved && "ob-panel--reserved"), style: dimensions.presence,
                    "aria-label": label || title, **attrs },
       Parts::PanelHeader.html(props.slice(*HEADER)), body)
  end

  private

  def dimensions
    [ width && "width: #{number(width)}px", height && "height: #{number(height)}px" ].compact.join("; ")
  end
end
