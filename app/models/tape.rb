# Everything the feeds process has heard, in memory, in one shape: the latest Tick of each market, its
# OrderBook and the Bars being built from its trades, and what each exchange's feed has counted.
# It lives on the reactor's one thread and is never shared: once a second `drain` hands what changed
# since the last drain to Tape::Writer, which saves it from a thread of its own, so no fiber waits on
# SQLite.
class Tape
  INTERVAL = 60
  # A bar stays open this long after its minute ends, for trades the exchange sends late. A trade
  # for a bar already sealed is counted in `late` and left out.
  GRACE = 2
  BOOK_LEVELS = 25

  # `quotes` are the latest Tick of every market whose feed is up, sampled at `at` (Quote), changed or not; a
  # batch with only those is empty, as nothing changed.
  Batch = Data.define(:ticks, :books, :bars, :prints, :feeds, :quotes, :at) do
    def empty? = ticks.empty? && books.empty? && bars.empty? && prints.empty? && feeds.empty?
  end
  # What one exchange's feed did since the last drain. `state` and the times are the latest; the
  # counts are what happened in between.
  FeedNews = Struct.new(:state, :connected_at, :last_message_at, :messages, :reconnects, :gaps, :last_error, :failed_at)

  def initialize(depths: {})
    @depths = depths
    @ticks = {}
    @books = {}
    @bars = {}
    @late = 0
    @sealed = nil
    @down = Set.new
    clear
  end

  attr_reader :late

  def tick(key) = @ticks[key]
  def book(key) = @books[key]

  def connected(exchange, at:)
    news(exchange).tap do |news|
      news.state = "connected"
      @down.delete(exchange)
      news.connected_at = at
    end
  end

  def failed(exchange, error, at:)
    news(exchange).tap do |news|
      news.state = "reconnecting"
      @down << exchange
      news.reconnects += 1
      news.gaps += 1 if error.is_a?(Exchange::Gap)
      news.last_error = "#{error.class}: #{error.message}".truncate(250)
      news.failed_at = at
    end
  end

  # One message from an exchange, read into events.
  def heard(exchange, events, at:)
    news = news(exchange)
    news.messages += 1
    news.last_message_at = at
    events.each { |event| record(event) }
  end

  # Forgets markets no longer watched, their tick and book, so one watched again starts from the
  # snapshot its exchange sends then.
  def forget(keys) = keys.each { |key| [ @ticks, @books ].each { |held| held.delete(key) } }

  def record(event)
    case event
    when Tick then on_tick(event)
    when BookChange then on_book(event)
    when Print then on_print(event)
    end
  end

  # What changed since the last drain; bars whose minute (and grace) has passed by `now` are handed on
  # for the last time and forgotten.
  def drain(now)
    bars = @dirty_bars.map { |key| @bars.fetch(key) }
    bars.each { |bar| close_on(bar) }
    @sealed = now - GRACE
    @bars.delete_if { |_, bar| bar.closes_at <= @sealed }
    Batch.new(ticks: @dirty_ticks.map { |key| @ticks.fetch(key) }, books: books_changed, bars: bars,
              prints: @prints, feeds: @news, quotes: quotes, at: now).tap { clear }
  end

  private

  def clear
    @dirty_ticks = Set.new
    @dirty_books = Set.new
    @dirty_bars = Set.new
    @prints = []
    @news = {}
  end

  def news(exchange)
    @news[exchange] ||= FeedNews.new(messages: 0, reconnects: 0, gaps: 0)
  end

  # Kraken's ticker sends only what changed; a missing figure keeps the last one.
  def on_tick(tick)
    last = @ticks[tick.key]
    @ticks[tick.key] = last ? last.with(**tick.to_h.compact) : tick
    @dirty_ticks << tick.key
  end

  def on_book(change)
    exchange = change.key.first
    (@books[change.key] ||= OrderBook.new(depth: @depths[exchange])).apply(change)
    @dirty_books << change.key
  end

  # Every trade is handed on as heard (Trade), late ones too; only a bar still open counts it.
  def on_print(print)
    @prints << print
    opened_at = Bar.opening(print.at, INTERVAL)
    bar_key = [ print.key, opened_at ]
    if @sealed && opened_at + INTERVAL <= @sealed
      @late += 1
      return
    end

    (@bars[bar_key] ||= Bar.new(print.key, opened_at, INTERVAL)) << print
    @dirty_bars << bar_key
  end

  def close_on(bar)
    tick = @ticks[bar.key]
    return unless tick

    bar.bid_close = tick.bid
    bar.ask_close = tick.ask
  end

  # The latest Tick of every market whose exchange's feed has not failed since it last connected.
  def quotes = @ticks.values.reject { |tick| @down.include?(tick.key.first) }

  def books_changed
    @dirty_books.map { |key| [ key, @books.fetch(key) ] }
  end
end
