# The Desk (Figma: Layouts / Desk 1920): Coinbase Advanced's arrangement at 1920 × 1080. Strip across
# the top, watchlist left, chart centre with compare and positions under it, book and trades right.
# Each method gives one widget's props (app/ui/widgets), read from what the feeds saved and what the
# person chose (Desk::State).
class Desk
  GAP = 8
  SIDE_W = 300
  RIGHT_W = 320
  CENTRE_W = 1920 - (GAP * 4) - SIDE_W - RIGHT_W
  MAIN_H = 1080 - 48 - GAP - 52 - (GAP * 2)
  CHART_H = 640
  LOWER_W = (CENTRE_W - GAP) / 2
  LOWER_H = MAIN_H - CHART_H - GAP
  BOOK_H = 560

  attr_reader :state

  def initialize(params = {}, now: Time.current)
    @now = now
    @pairs = Pair.watched
    @state = Desk::State.new(params, @pairs.map(&:symbol))
  end

  # Changes whenever the feeds save anything: the page's ETag.
  def version
    [ Ticker, BookSnapshot, Candle, Feed, Listing ].map { |model| model.maximum(:updated_at)&.to_f } + Watch.version
  end

  def app_bar = { layouts: [ "Desk" ], layout: "Desk", connected: connected }

  def strip
    { markets: quotes.all.map do |q|
      { symbol: q.symbol, last: q.last, change: q.change, attrs: { "data-symbol": q.symbol } }
    end,
      live: connected.any? }
  end

  def watchlist
    list = state.tab("watchlist-list", %w[All])
    { rows: quotes.all.map(&:to_h), selected: state.symbol("watchlist"), list: list, lists: %w[All],
      query: state.query, link: state.link("watchlist"), width: SIDE_W, height: MAIN_H, attrs: attrs("watchlist") }
  end

  def chart
    chart = Desk::Chart.new(pair("chart"), state.tab("chart-interval", Desk::Chart::INTERVALS.keys, "1m"), now: @now)
    { symbol: state.symbol("chart"), candles: chart.candles, interval: chart.interval,
      intervals: Desk::Chart::INTERVALS.keys, label_every: chart.label_every, link: state.link("chart"),
      width: CENTRE_W, height: CHART_H, attrs: attrs("chart"), empty: "No trades saved for this market yet." }
  end

  def compare
    period = state.tab("compare-period", Desk::Compare::PERIODS.keys)
    compare = Desk::Compare.new(@pairs, period, first: state.symbol("compare"), now: @now)
    { series: compare.series, period: period, periods: Desk::Compare::PERIODS.keys, ticks: compare.ticks,
      link: state.link("compare"), width: LOWER_W, height: LOWER_H, attrs: attrs("compare") }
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

  def positions
    { tab: state.tab("account-account", Widgets::PositionsBalances::TABS), width: LOWER_W, height: LOWER_H,
      attrs: { id: "desk-account", "data-widget": "account" } }
  end

  def book
    source = state.tab("book-venue", [ "Aggregated", *Parts::VenueTag::VENUES ])
    levels = Desk::Book.new(pair("book"), source)
    { **market("book"), asks: levels.asks, bids: levels.bids, step: 0.01, mix: levels.mix.presence, source: source,
                        **last_of("book"), width: RIGHT_W, height: BOOK_H }
  end

  def trades
    large = Widgets::RecentTrades.large_label(50_000)
    { **market("trades"), trades: Desk::Trades.new(pair("trades")).rows,
                          large_only: state.tab("trades-filter", [ "All", large ]) == large,
                          width: RIGHT_W, height: MAIN_H - BOOK_H - GAP, empty: "No trades in the last 15 minutes." }
  end

  private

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
