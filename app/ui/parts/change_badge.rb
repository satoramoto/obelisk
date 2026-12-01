# A 24h (or period) change in a toned pill (Figma: Change Badge). `change` is in percent.
class Parts::ChangeBadge < Part
  props :change

  def html
    el("span", { class: "ob-change-badge ob-num", "data-direction": Format.direction(change) }, Format.percent(change))
  end
end
