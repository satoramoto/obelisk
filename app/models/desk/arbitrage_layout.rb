# The Desk's Arbitrage layout (`layout=Arbitrage`): the Watchlist, the Edge and Gaps in the middle, the
# Lean and the Order Book on the right, each on the coin of its market across exchanges.
module Desk::ArbitrageLayout
  EDGE_H = 470
  LEAN_H = 380

  # The Arbitrage layout's widgets: the coin of the widget's market, across exchanges (Desk::Arbitrage).
  def edge
    size = Desk::Arbitrage.size(state.tab("edge-size", Desk::Arbitrage::SIZES.map { |s| Format.dollars(s) }))
    { **arbitrage("edge").edge(size), **coin("edge"),
      **frame("edge", Desk::CENTRE_W, EDGE_H, markets: symbols, linkable: true) }
  end

  def gaps
    { **arbitrage("gaps").gaps(state.tab("gaps-filter", Widgets::GapLog.defaults[:filters])), **coin("gaps"),
      **frame("gaps", Desk::CENTRE_W, Desk::MAIN_H - EDGE_H - Desk::GAP, markets: symbols, linkable: true) }
  end

  def lean
    { **arbitrage("lean").lean(state.tab("lean-band", Arbitrage::Lean::BANDS.keys, "50bp")), **coin("lean"),
      **frame("lean", Desk::RIGHT_W, LEAN_H, markets: symbols, linkable: true) }
  end

  # The Order Book beside them, as tall as the Lean leaves.
  def arbitrage_book
    book.merge(frame("book", Desk::RIGHT_W, Desk::MAIN_H - LEAN_H - Desk::GAP, markets: symbols, linkable: true))
  end

  private

  # One Desk::Arbitrage a coin, shared by the widgets that show it.
  def arbitrage(widget)
    base = pair(widget).base
    (@arbitrage ||= {})[base] ||= Desk::Arbitrage.new(base, now: @now)
  end

  # A coin widget's header shows the coin; its address keeps the market, for its link group.
  def coin(widget) = { symbol: pair(widget).base, link: state.link(widget), attrs: attrs(widget) }
end
