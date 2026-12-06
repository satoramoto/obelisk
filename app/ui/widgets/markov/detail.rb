module Widgets::Markov::Detail
  private

  def detail
    return empty_detail unless chain && asset != benchmark

    el("section", { class: "ob-markov__detail", "aria-label": "Selected pair chain" },
       heading, observed_note, stats,
       el("h3", {}, "Historical next state"), next_caption, next_states,
       transition_matrix, history,
       note("Observed frequencies, not a validated forecast. Empty rows have no estimate; " \
            "small counts can change sharply."))
  end

  def empty_detail
    invalid = asset == benchmark && asset
    message = if invalid
                "Choose two different markets to inspect their chain."
              else
                "Watch at least two markets on this venue with the same quote currency."
              end
    el("div", { class: "ob-markov__empty", role: invalid ? "alert" : "status" }, message)
  end

  def observed_note
    note("#{"Stale · " if chain[:stale]}Last observed close: #{chain[:latest_at] || "none"}")
  end

  def transition_matrix = Parts::TransitionMatrix.html(rows: chain[:rows], current: chain[:latest_state])

  def heading
    el("div", { class: "ob-markov__heading" }, el("h2", {}, "#{asset} / #{benchmark}"),
       Parts::StateTag.html(state: chain[:latest_state]))
  end

  def stats
    el("div", { class: "ob-markov__stats" },
       el("span", {}, "#{chain[:samples]} / #{chain[:expected_samples]} returns"),
       el("span", {}, "#{Format.fixed(chain[:coverage] * 100, 1)}% coverage"),
       el("span", {}, "#{chain[:transitions]} adjacent transitions"))
  end

  def current_row = chain[:rows].find { |row| row[:state] == chain[:latest_state] }

  def next_caption
    current = current_row
    note(current ? "After #{current[:state]} · #{current[:count]} observed transitions" : "No observed state yet")
  end

  def next_states
    el("div", { class: "ob-markov__next" }, (current_row&.fetch(:cells) || []).map do |cell|
      el("div", {}, el("span", { "aria-hidden": "true" }, "→"), Parts::StateTag.html(state: cell[:state]),
         el("strong", { class: "ob-num" }, Parts::TransitionMatrix.probability(cell[:probability])))
    end)
  end
end
