# App Bar: the mark, saved layouts as tabs (+ adds one), the venues' connection, the read-only badge,
# the Edit layout toggle and the signed-in person.
class Widgets::AppBar < Widget
  VENUES = Parts::VenueTag::VENUES

  props :layouts, :layout, connected: VENUES, editing: false, initial: "S", width: nil, backfill: nil, update: nil

  def html
    el("header", { class: "ob-app-bar", style: bar_width },
       logo, nav, el("span", { class: "ob-spacer" }), status, el("span", { class: "ob-app-bar__badge" }, "Read-only"),
       backfill, update,
       el("button", { type: "button", class: "ob-button", "aria-pressed": editing.to_s },
          Icons.icon(:layout, 14), editing ? "Done" : "Edit layout"),
       el("span", { class: "ob-app-bar__avatar", "aria-label": "Account" }, initial))
  end

  private

  def bar_width = width && "width: #{number(width)}px"

  def logo = el("span", { class: "ob-app-bar__logo" }, Icons.mark, el("span", { class: "ob-app-bar__name" }, "Obelisk"))

  def nav
    el("nav", { class: "ob-app-bar__layouts", "aria-label": "Layouts" },
       Parts::Tabs.html(tabs: layouts, active: layout, label: "Layouts"),
       el("button", { type: "button", class: "ob-icon-button", "aria-label": "New layout" }, Icons.icon(:plus)))
  end

  def status_word
    return "Offline" if connected.empty?

    connected.size == VENUES.size ? "Live" : "Partial"
  end

  def status
    live = connected.size == VENUES.size
    el("span", { class: "ob-app-bar__status", "data-live": live.to_s },
       el("span", { class: "ob-app-bar__status-dot" }),
       el("span", { class: "ob-app-bar__status-word" }, status_word),
       el("span", { class: "ob-num ob-secondary" },
          VENUES.map { |venue| "· #{connected.include?(venue) ? venue : "#{venue}×"}" }.join(" ")))
  end
end
