# A composition of the shared Panel, Tabs, VenueTag, RelativeMatrix, StateTag and TransitionMatrix.
class Widgets::Markov < Widget
  include Widgets::Markov::Detail
  include Widgets::Markov::History
  include Widgets::Markov::Guide

  props :symbols, :matrix, :asset, :benchmark, :from, :to, :chain,
        venue: "CB", quote: "USD", interval: "5m", window: "7D", band: "10bp", width: 1500, height: 850,
        guide_open: false, attrs: {}

  def html
    panel("Relative Markov chains", controls, sources,
          el("div", { class: "ob-markov__body" }, guide, overview, detail),
          el("footer", { class: "ob-markov__footer" },
             "Calculated by Obelisk · same venue and quote · UTC boundaries · refreshes within 30 seconds"))
  end

  private

  def control(label, tabs, active)
    el("div", { class: "ob-markov__control" }, el("span", {}, label),
       Parts::Tabs.html(tabs: tabs, active: active, label: label))
  end

  def controls
    Parts::Panel.toolbar(control("Interval", PairMovement::INTERVALS.keys, interval),
                         control("Window", Desk::Markov::WINDOWS.keys, window),
                         control("Band", Desk::Markov::BANDS.keys, band))
  end

  def sources
    Parts::Panel.toolbar(control("Venue", Desk::Markov::VENUES.keys, venue),
                         control("Quote", Desk::Markov::QUOTES, quote), el("span", { class: "ob-spacer" }),
                         Parts::VenueTag.html(venue: venue), el("span", { class: "ob-markov__note" }, quote))
  end

  def overview
    el("section", { class: "ob-markov__overview", "aria-label": "All pair comparisons" },
       el("h2", {}, "Every pair, one clock"), note("Latest closed #{interval} candle · #{to}"),
       Parts::RelativeMatrix.html(props.slice(:symbols, :matrix, :asset, :benchmark)),
       note("Row versus column · log-return bp · select a cell to inspect its chain"), definition)
  end

  def definition
    el("div", { class: "ob-markov__definition" }, el("h3", {}, "Tracking band: ±#{band}"),
       el("p", {}, "Below the band: underperforming. Inside: tracking. Above: outperforming."),
       el("p", {}, "Each return compares the same two closed candle boundaries. Missing endpoints stay missing."),
       el("p", { class: "ob-num" }, "#{from} → #{to}"))
  end

  def note(text) = el("p", { class: "ob-markov__note" }, text)
end
