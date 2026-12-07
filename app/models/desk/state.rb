# What the person has chosen on the Desk, read from the page's address so every refresh draws the same
# Desk: each link group's market, each widget's link group (or its own market when it has none), and
# each widget's tabs. Anything not understood falls back to the default.
#
#   group-amber=ETH-USD   chart-link=violet   chart-symbol=SOL-USD   chart-interval=5m
class Desk::State
  LINKS = Parts::PanelHeader::LINKS
  GROUP_DEFAULTS = { "amber" => 0, "cyan" => 0, "violet" => 1, "lime" => 2 }.freeze
  WIDGET_LINKS = { "watchlist" => "amber", "chart" => "amber", "book" => "amber", "trades" => "amber",
                   "compare" => "cyan", "edge" => "amber", "gaps" => "amber", "lean" => "amber" }.freeze
  WIDGETS = %w[watchlist chart compare account book trades edge gaps lean relative markov history].freeze
  # The Desk's layouts (`layout=Arbitrage`): the Desk, or one coin across exchanges.
  LAYOUTS = %w[Desk Arbitrage Markov History].freeze

  def initialize(params, symbols)
    @params = params.to_h.transform_keys(&:to_s)
    @symbols = symbols
  end

  # The widget's link group: none, amber, cyan, violet or lime.
  def link(widget) = choice("#{widget}-link", LINKS, WIDGET_LINKS.fetch(widget))

  # The market a widget shows: its group's, or its own when it is in none.
  def symbol(widget)
    group = link(widget)
    return choice("#{widget}-symbol", @symbols, @symbols.first) if group == "none"

    choice("group-#{group}", @symbols, @symbols[GROUP_DEFAULTS.fetch(group)] || @symbols.first)
  end

  # A tab's value, if it is one of `tabs`; else `default`.
  def tab(key, tabs, default = tabs.first) = choice(key, tabs, default)

  # The widget that fills the Desk (`expand=chart`), and the widget whose menu is open (`menu=chart`).
  def expanded = choice("expand", WIDGETS, nil)
  def menu = choice("menu", WIDGETS, nil)

  def layout = choice("layout", LAYOUTS, LAYOUTS.first)
  def history? = layout == "History"
  def history_selection = @params.slice("history-venue", "history-side", "history-q", "history-page")

  def markov? = layout == "Markov"
  def refresh_period = markov? || expanded == "markov" ? 30 : 60
  def markov_guide? = @params["markov-guide"] == "open"
  def markov_selection = @params.slice("markov-asset", "markov-benchmark")

  def arbitrage? = layout == "Arbitrage"

  def query = @params["watchlist-q"].to_s.first(40)

  # Whether the pair browser is open, and what it is searching for.
  def browsing? = @params["browse"] == "open"
  def browse_query = @params["browse-q"].to_s.first(40)

  private

  def choice(key, allowed, default)
    value = @params[key]
    allowed.include?(value) ? value : default
  end
end
