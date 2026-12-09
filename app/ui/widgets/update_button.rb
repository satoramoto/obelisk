# Clickable desktop updater icon button in the App Bar (docs/desktop.md, "Updates").
# Only rendered when running inside a released Obelisk.app that publishes `update-status.json`.
class Widgets::UpdateButton < Widget
  props :state, :title, badge: nil, busy: false

  # 16 × 16 SVG paths: upward arrow when ready to install, circular refresh arrow otherwise.
  REFRESH_PATH = "M13 8a5 5 0 1 1-1.46-3.54M13 3v2.5h-2.5".freeze
  READY_PATH = "M8 12.5V3.5M4.5 7L8 3.5L11.5 7".freeze

  def html
    attrs = {
      type: "button",
      class: button_class,
      "data-state": state,
      title: title,
      "aria-label": title,
      disabled: busy || nil
    }
    el("button", attrs, icon_svg, badge_el)
  end

  private

  def button_class
    badge ? "ob-button ob-update-button" : "ob-icon-button ob-update-button"
  end

  def icon_svg
    path = state == "ready" ? READY_PATH : REFRESH_PATH
    el("svg", { class: "ob-icon", width: 14, height: 14, viewBox: "0 0 16 16", fill: "none", "aria-hidden": "true" },
       el("path", { d: path, stroke: "currentColor", "stroke-width": 1.4,
                    "stroke-linecap": "round", "stroke-linejoin": "round" }))
  end

  def badge_el
    return unless badge

    el("span", { class: "ob-update-button__label" }, el("span", { class: "ob-update-button__dot" }), badge)
  end
end
