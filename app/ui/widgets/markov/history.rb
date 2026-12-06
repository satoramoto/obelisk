module Widgets::Markov::History
  private

  def history
    el("div", { class: "ob-markov__history" }, el("h3", {}, "Recent states"), timeline, time_labels,
       el("div", { class: "ob-markov__legend" },
          [ *Parts::StateTag::NAMES.keys, nil ].map { |state| Parts::StateTag.html(state: state) }))
  end

  def timeline
    points = chain[:timeline]
    el("div", { class: "ob-markov__timeline", role: "img",
                "aria-label": "#{points.size} candle slots; underperforming, tracking, outperforming or missing" },
       points.map { |point| slot(point) })
  end

  def time_labels
    points = chain[:timeline]
    el("div", { class: "ob-markov__time-labels ob-num" }, el("span", {}, points.first&.fetch(:at) || "—"),
       el("span", {}, points.last&.fetch(:at) || "—"))
  end

  def slot(point)
    value = point[:return_bps]
    title = "#{point[:at]} · #{point[:state] || "Missing"}#{value.nil? ? "" : " · #{Format.fixed(value, 1)} log bp"}"
    el("span", { "data-state": point[:state] || "missing", title: title })
  end
end
