require "async"

# Fills in the last HOURS of every watched market from its exchange's public REST trade history
# (docs/backfill.md): the trades, on PostgreSQL, and the minute candles the Desk's chart reads, on
# either store. The exchanges are read side by side, a fiber each in one reactor, a market at a time
# and a page at a time, paced to each exchange's limit (Exchange::*#history_pause).
#
# Run it as often as you like, beside the feeds or not: a trade already saved, by the feeds or by a
# backfill before, is left as it is, and so is a minute that already has a candle. What it adds to
# the trades is folded into Timescale's bars when it is done.
class Backfill
  HOURS = 72

  attr_reader :exchanges, :from, :to

  def span = from...to

  # Every exchange, on the markets the watchlist names, over the last `hours`.
  def self.watched(hours: HOURS, now: Time.current, **options)
    new(watched_exchanges, from: now - hours.hours, to: now, **options)
  end

  # What was missed while nothing was saving (the desktop app was closed): every watched market, from
  # the newest minute candle any market has, to now. Nothing saved yet, or a gap longer than HOURS,
  # starts HOURS back, so the first launch fills the last three days. A minute already saved is kept.
  def self.missed(now: Time.current, **options)
    earliest = now - HOURS.hours
    from = [ Candle.last_minute || earliest, earliest ].max
    new(watched_exchanges, from: from, to: now, **options)
  end

  def self.watched_exchanges
    symbols = Watch.symbols_by_exchange
    Exchange::NAMES.map { |name| Exchange.named(name, symbols.fetch(name)) }
  end
  private_class_method :watched_exchanges

  # Options: `get` reads a URL (Catalog.get); `pause` waits between pages; `trades` whether to keep
  # the trades (PostgreSQL keeps days of them, SQLite minutes); `refresh` whether to fold them into
  # Timescale's bars; `log` is given each market's Result as it finishes.
  def initialize(exchanges, from:, to:, **options)
    @exchanges = exchanges
    @from = from
    @to = to
    @get = options.fetch(:get) { Catalog.method(:get) }
    @pause = options.fetch(:pause) { ->(seconds) { sleep seconds } }
    @trades = options.fetch(:trades) { Timescale.enabled? }
    @refresh = options.fetch(:refresh) { Timescale.enabled? }
    @log = options.fetch(:log) { ->(_line) {} }
    @lock = Thread::Mutex.new
  end

  # Backfills every market, then the bars; one Result a market.
  def run
    Market.watch!(exchanges)
    @run = BackfillRun.begin!(exchanges, from: from, to: to)
    ids = Market.ids_by_key
    results = read_exchanges(ids)
    refresh_bars(results)
    @run.finish!
    results
  rescue StandardError, Interrupt
    @run&.stop!
    raise
  end

  private

  def read_exchanges(ids)
    Sync do |task|
      exchanges.map { |exchange| task.async { exchange_results(exchange, ids) } }.flat_map(&:wait)
    end
  end

  def refresh_bars(results)
    Timescale.refresh_bars!(from) if @refresh && results.any? { |result| result.saved.positive? }
  end

  # All fibers share one progress record. A database write may yield while that record is dirty,
  # so progress changes use the same mutex as candle and trade writes.
  def exchange_results(exchange, ids)
    results = []
    while (symbol = @lock.synchronize { @run.claim!(exchange.name) })
      result = market(exchange, symbol, ids.fetch([ exchange.name, symbol ]))
      @lock.synchronize { @run.record!(result, finished: true) }
      @log.call(result.to_s)
      results << result
    end
    results
  end

  # One market: its history a page at a time, each page's new trades saved as it comes, and its
  # minutes' candles at the end.
  def market(exchange, symbol, market_id)
    result = Result.new(exchange.name, symbol)
    minutes = Minutes.new
    read(exchange, symbol, result) { |prints| page(market_id, prints, result, minutes) }
    result.candles = @lock.synchronize { Candle.fill!(minutes.bars(span), market_id: market_id) }
    result
  end

  # Each page of a market's history, paced. A failure stops the market, keeps what was read, and is reported.
  def read(exchange, symbol, result)
    exchange.history(symbol, span, get: @get, skipped: result.skipped).each do |prints|
      yield prints
      @pause.call(exchange.history_pause)
    end
  rescue StandardError => e
    result.error = "#{e.class}: #{e.message}"
  end

  # The database is reached from one fiber at a time.
  def page(market_id, prints, result, minutes)
    result.fetched += prints.size
    minutes.add(prints)
    result.tally(@lock.synchronize { Trade.fill!(prints, market_id: market_id) }) if @trades
    @lock.synchronize { @run.record!(result) }
  end
end
