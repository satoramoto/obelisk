# The reading guide is the twin of ui/src/widgets/Markov/Markov.guide.ts.
module Widgets::Markov::Guide
  SECTIONS = [
    [ "1. Set the comparison",
      "Choose a venue and quote currency, then an Interval and Window. Interval is the time between observations; " \
      "Window is the history used to count transitions. Start with Coinbase, USD, 5m and 7D." ],
    [ "2. Read row versus column",
      "Select the ETH-USD row and BTC-USD column to study ETH relative to BTC. Positive means the row outperformed " \
      "the column; negative means it underperformed. Both coins can fall in dollars while one outperforms the other. " \
      "Values are log-return basis points (bp); 100bp is approximately a 1% relative move." ],
    [ "4. Read the next-state probabilities",
      "The selected pair’s latest state chooses the “Historical next state” row. In the transition table, read " \
      "from the state on the left to the next state across the top, one interval later. If 12 of 20 transitions " \
      "from tracking led to outperforming, that cell shows 60%. The diagonal means the state stayed the same." ],
    [ "5. Check the evidence",
      "Coverage is matched returns divided by possible returns in the window. Each return needs both coins’ " \
      "closes at both candle boundaries. Missing data breaks the chain; it is never filled with a zero return. " \
      "“Stale” means the latest closed interval is missing. The timeline shows only the last 120 slots, while " \
      "the counts use the whole Window. Times are UTC." ],
    [ "6. Compare before drawing conclusions",
      "Inspect the transition counts as well as the percentages: 100% from one transition is weak evidence. " \
      "Try another Window, Interval or Band and check whether the pattern holds. These are historical frequencies, " \
      "not a validated forecast or a trading signal." ]
  ].freeze
  STATES = [ [ "underperforming", "Below the negative band." ],
             [ "tracking", "Inside the band, including its boundaries." ],
             [ "outperforming", "Above the positive band." ] ].freeze

  private

  def guide
    el("details", { class: "ob-markov__guide", open: guide_open },
       el("summary", { class: "ob-markov__guide-trigger" }, "How to use and read this"),
       el("div", { class: "ob-markov__guide-content" },
          SECTIONS.first(2).map { |title, text| guide_section(title, text) }, guide_states,
          SECTIONS.drop(2).map { |title, text| guide_section(title, text) }))
  end

  def guide_section(title, text) = el("section", {}, el("h3", {}, title), el("p", {}, text))

  def guide_states
    el("section", {}, el("h3", {}, "3. Turn movement into states"),
       el("p", {}, "Band sets the neutral zone around zero. At 10bp, movements within ±10 log bp (about ±0.10%) " \
                  "count as tracking. This is a tolerance, not statistical confidence."),
       el("ul", { class: "ob-markov__guide-states" }, STATES.map do |state, text|
         el("li", {}, Parts::StateTag.html(state: state), " ", text)
       end),
       el("p", {}, "Example: ETH rises 2% while BTC rises 1%. ETH/BTC gains about 98.5 log bp, so a 10bp band " \
                  "classifies that interval as outperforming."))
  end
end
