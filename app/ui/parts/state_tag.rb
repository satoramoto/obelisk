# A relative-return state, named as well as coloured.
class Parts::StateTag < Part
  NAMES = { "underperforming" => "Underperforming", "tracking" => "Tracking",
            "outperforming" => "Outperforming" }.freeze
  props :state

  def html
    el("span", { class: "ob-state-tag", "data-state": state || "missing" }, state ? NAMES.fetch(state) : "Missing")
  end
end
