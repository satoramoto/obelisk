# The Desk (Figma: Layouts / Desk 1920): Coinbase Advanced's arrangement at 1920 × 1080. Strip across
# the top, watchlist left, chart centre with compare and positions under it, book and trades right.
# Each method gives one widget's props (app/ui/widgets), read from what the feeds saved and what the
# person chose (Desk::State).
class Desk
  include Desk::HistoryLayout
  include Desk::ArbitrageLayout

  GAP = 8
  SIDE_W = 300
  RIGHT_W = 320
  CENTRE_W = 1920 - (GAP * 4) - SIDE_W - RIGHT_W
  MAIN_H = 1080 - 48 - GAP - 52 - (GAP * 2)
  CHART_H = 640
  LOWER_W = (CENTRE_W - GAP) / 2
  LOWER_H = MAIN_H - CHART_H - GAP
  BOOK_H = 560
  FULL_W = 1920 - (GAP * 2)

  # Each widget on the Desk: its name in the address, what draws it, and the method that gives its props.
  WIDGETS = {
    "watchlist" => [ Widgets::Watchlist, :watchlist ], "chart" => [ Widgets::PriceChart, :chart ],
    "compare" => [ Widgets::MarketCompare, :compare ], "account" => [ Widgets::PositionsBalances, :positions ],
    "book" => [ Widgets::OrderBook, :book ], "trades" => [ Widgets::RecentTrades, :trades ],
    "edge" => [ Widgets::EdgeLadder, :edge ], "gaps" => [ Widgets::GapLog, :gaps ],
    "markov" => [ Widgets::Markov, :markov ], "history" => [ Widgets::TradeHistory, :history ],
    "lean" => [ Widgets::BookLean, :lean ], "relative" => [ Widgets::RelativeMovement, :relative ]
  }.freeze

  attr_reader :state

  def initialize(params = {}, now: Time.current)
    @backfill_open = params["backfill"] == "open"
    @now = now
    @pairs = Pair.watched
    @state = Desk::State.new(params, @pairs.map(&:symbol))
  end

  # Changes whenever the feeds save anything: the page's ETag.
  def version
    [ Ticker, BookSnapshot, Candle, Feed, Listing, Dislocation ].map { |model| model.maximum(:updated_at)&.to_f } +
      Watch.version + history_version +
      [ backfill_run&.updated_at&.to_f, DesktopUpdate.version, @now.to_i / state.refresh_period ]
  end

  def backfill_run = @backfill_run ||= BackfillRun.latest
  def backfill = { markets: backfill_run&.markets || [], hours: backfill_run&.hours || 0, open: @backfill_open }

  def app_bar = { layouts: Desk::State::LAYOUTS, layout: state.layout, connected: connected }

  def strip
    { markets: quotes.all.map do |q|
      { symbol: q.symbol, last: q.last, change: q.change, attrs: { "data-symbol": q.symbol } }
    end,
      live: connected.any? }
  end

  def watchlist
    list = state.tab("watchlist-list", %w[All])
    { rows: quotes.all.map(&:to_h), selected: state.symbol("watchlist"), list: list, lists: %w[All],
      query: state.query, link: state.link("watchlist"), attrs: attrs("watchlist"),
      **frame("watchlist", SIDE_W, MAIN_H, linkable: true) }
  end

  def chart
    chart = Desk::Chart.new(pair("chart"), state.tab("chart-interval", Desk::Chart::INTERVALS.keys, "1m"), now: @now)
    { symbol: state.symbol("chart"), candles: chart.candles, interval: chart.interval,
      intervals: Desk::Chart::INTERVALS.keys, link: state.link("chart"),
      **frame("chart", CENTRE_W, CHART_H, markets: symbols, linkable: true), attrs: attrs("chart"),
      empty: "No trades saved for this market yet." }
  end

  def compare
    period = state.tab("compare-period", Desk::Compare::PERIODS.keys)
    compare = Desk::Compare.new(@pairs, period, first: state.symbol("compare"), now: @now)
    { series: compare.series, period: period, periods: Desk::Compare::PERIODS.keys, ticks: compare.ticks,
      link: state.link("compare"), attrs: attrs("compare"),
      **frame("compare", LOWER_W, LOWER_H, markets: symbols, linkable: true) }
  end

  # The pair browser over the Desk, while it is open (`browse=open`): the catalog searched and
  # trimmed (PairCatalog), with how many pairs match and when the catalog was read.
  def browser
    return unless state.browsing?

    quote = state.tab("browse-quote", PairCatalog::QUOTES)
    catalog = PairCatalog.new(query: state.browse_query, quote: quote, watched: @pairs.map(&:symbol))
    rows = catalog.rows
    { rows: rows.map(&:to_h), query: state.browse_query, quote: quote, quotes: PairCatalog::QUOTES,
      note: browser_note(rows.size, catalog.size), attrs: { id: "desk-browse", "data-widget": "browse" } }
  end

  def relative
    period = state.tab("relative-period", Desk::Relative::PERIODS.keys, "24H")
    { **Desk::Relative.new(period, now: @now).props, **frame("relative", LOWER_W, LOWER_H),
      attrs: { id: "desk-relative", "data-widget": "relative" } }
  end

  def markov
    { **Desk::Markov.new(state, now: @now).props, **frame("markov", FULL_W, MAIN_H),
      guide_open: state.markov_guide?, attrs: { id: "desk-markov", "data-widget": "markov" } }
  end

  def positions
    { tab: state.tab("account-account", Widgets::PositionsBalances::TABS), **frame("account", LOWER_W, LOWER_H),
      attrs: { id: "desk-account", "data-widget": "account" } }
  end

  def book
    source = state.tab("book-venue", [ "Aggregated", *Parts::VenueTag::VENUES ])
    levels = Desk::Book.new(pair("book"), source)
    { **market("book"), asks: levels.asks, bids: levels.bids, step: 0.01, mix: levels.mix.presence, source: source,
                        **last_of("book"), **frame("book", RIGHT_W, BOOK_H, markets: symbols, linkable: true) }
  end

  def trades
    large = Widgets::RecentTrades.large_label(50_000)
    { **market("trades"), trades: Desk::Trades.new(pair("trades")).rows,
                          large_only: state.tab("trades-filter", [ "All", large ]) == large,
                          **frame("trades", RIGHT_W, MAIN_H - BOOK_H - GAP, markets: symbols, linkable: true),
                          empty: "No trades in the last 15 minutes." }
  end

  # The widget that fills the Desk, as what draws it and its props; nil while none is expanded.
  def expanded
    klass, props = WIDGETS[state.expanded]
    [ klass, public_send(props) ] if klass
  end

  private

  # A widget's size on the grid, or the whole Desk under the strip while it is expanded; and its menu,
  # offering `offer` (markets, link groups), while it is open.
  def frame(widget, width, height, **offer)
    full = state.expanded == widget
    { width: full ? FULL_W : width, height: full ? MAIN_H : height, expanded: full,
      menu: state.menu == widget ? offer : nil }
  end

  def symbols = @pairs.map(&:symbol)

  def quotes = @quotes ||= Desk::Quotes.new(@pairs, now: @now)

  def browser_note(shown, size)
    read_at = PairCatalog.read_at
    count = shown < size ? "#{shown} of #{size.to_fs(:delimited)}" : size.to_fs(:delimited)
    "#{count} pairs · #{read_at ? "catalog read #{read_at.utc.strftime("%H:%M")} UTC" : "no catalog read yet"}"
  end

  def pair(widget) = @pairs.find { |p| p.symbol == state.symbol(widget) } || Pair.new("BTC", "USD")

  def last_of(widget)
    quote = quotes[state.symbol(widget)]
    { last: quote&.last, last_change: quote&.change || 0 }
  end

  # What every widget on one market is drawn with: the market, its link group, and the Desk's attributes.
  def market(widget)
    { symbol: state.symbol(widget), base: pair(widget).base, quote: pair(widget).quote, link: state.link(widget),
      attrs: attrs(widget) }
  end

  def attrs(widget) = { id: "desk-#{widget}", "data-widget": widget, "data-symbol": state.symbol(widget) }

  # The venues whose feed is connected and has heard something in the last STALE seconds.
  def connected
    @connected ||= Feed.ordered.select { |feed| feed.state == "connected" && feed.age(@now)&.<(Feed::Stream::STALE) }
                       .map { |feed| Parts::VenueTag::CODES.fetch(feed.exchange) }
  end
end
