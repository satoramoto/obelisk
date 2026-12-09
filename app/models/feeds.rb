require "async"

# The feeds process (bin/feeds): one Async reactor on one thread, each exchange's Feed::Stream a fiber
# in it, and a fiber that drains the Tape to the Tape::Writer every FLUSH seconds. The streams'
# sockets yield to each other while they wait, so three exchanges cost one thread; only the writer has
# a thread of its own.
#
# Configured from the database (Feeds.configured), two more fibers run: one reads the watchlist every
# WATCH seconds and moves each stream to the markets it names, subscribing and unsubscribing on the
# open connection; one reads each exchange's catalog of markets (Catalog) when the process starts and
# every Catalog::EVERY seconds. Both reach the database only through the writer's thread
# (Tape::Writer#ask).
#
# An exchange the Rust engine hears (OBELISK_ENGINE=coinbase, docs/engine.md) is not streamed here; its
# catalog is still read here, as Rails owns the listings.
class Feeds
  FLUSH = 1
  WATCH = 2

  attr_reader :exchanges, :tape

  # Every exchange, each on the markets the watchlist names (Watch.symbols_by_exchange).
  def self.configured
    symbols = Watch.symbols_by_exchange
    new(Exchange::NAMES.map { |name| Exchange.named(name, symbols.fetch(name)) },
        watchlist: Watch.method(:symbols_by_exchange), catalog: Catalog.new, engine: engine)
  end

  # The exchanges the Rust engine hears instead of this process.
  def self.engine = ENV.fetch("OBELISK_ENGINE", "").split(",").map(&:strip) & Exchange::NAMES

  # `following[:watchlist]`: what to watch, { exchange => symbols }, read again every WATCH seconds;
  # without it the exchanges keep the symbols given. `following[:catalog]`: a Catalog to read the
  # exchanges' markets with; without it none is read. `following[:engine]`: the names of exchanges the
  # engine hears, which are not streamed.
  def initialize(exchanges, connect: WebSocketConnection.method(:connect), clock: Feed::Clock.new, **following)
    @exchanges = exchanges
    @connect = connect
    @get = following.fetch(:get) { Catalog.method(:get) }
    @clock = clock
    @watchlist = following[:watchlist]
    @catalog = following[:catalog]
    @engine = following.fetch(:engine, [])
    @tape = Tape.new(depths: exchanges.to_h { |exchange| [ exchange.name, exchange.try(:depth) ] })
    @stop = false
  end

  # Safe from a signal handler: it only sets a flag the flushing fiber reads.
  def stop! = @stop = true
  def stopping? = @stop

  # The exchanges this process streams: all of them but the engine's.
  def streamed = exchanges.reject { |exchange| @engine.include?(exchange.name) }

  # Runs until stop! (or, in tests, for `flushes` drains), then saves what is in hand.
  def run(flushes: nil)
    Market.watch!(streamed)
    writer = Tape::Writer.new.start
    Sync { |task| react(task, writer, flushes) }
  ensure
    writer&.<<(tape.drain(@clock.now))
    writer&.stop
  end

  private

  def react(task, writer, flushes)
    streams = streamed.map { |exchange| runner_for(exchange) }
    fibers = streams.map { |stream| task.async { stream.run } }
    fibers << task.async { follow(streams, writer) } if @watchlist
    fibers << task.async { read_catalogs(writer) } if @catalog
    flush(writer, flushes)
    fibers.each(&:stop)
  end

  def runner_for(exchange)
    if exchange.respond_to?(:polling?) && exchange.polling?
      Feed::Poller.new(exchange, tape: tape, get: @get, clock: @clock)
    else
      Feed::Stream.new(exchange, tape: tape, connect: @connect, clock: @clock)
    end
  end

  def flush(writer, flushes)
    count = 0
    until stopping? || (flushes && count >= flushes)
      sleep FLUSH
      writer << tape.drain(@clock.now)
      count += 1
    end
  end

  # Moves each stream to what the watchlist names whenever it changes. The markets a new watch needs
  # are added, and the writer reads their ids, before any stream subscribes to them.
  def follow(streams, writer)
    watching = streams.to_h { |stream| [ stream.exchange.name, stream.exchange.symbols ] }
    until stopping?
      wanted = writer.ask { @watchlist.call }
      retune(streams, wanted, writer) unless wanted == watching
      watching = wanted
      sleep WATCH
    end
  end

  def retune(streams, wanted, writer)
    writer.ask do
      Market.watch!(wanted.map { |name, symbols| Exchange.named(name, symbols) })
      writer.reload_ids!
    end
    streams.each { |stream| stream.retune(wanted.fetch(stream.exchange.name, [])) }
  end

  def read_catalogs(writer)
    until stopping?
      exchanges.each { |exchange| read_catalog(exchange, writer) }
      sleep Catalog::EVERY
    end
  end

  # Reads one exchange's catalog in this fiber and saves it on the writer's thread; a failure is
  # logged, and the listings saved before stay.
  def read_catalog(exchange, writer)
    listings = @catalog.read(exchange)
    writer.ask do
      Listing.record!(exchange.name, listings)
      PredictionContract.record!(exchange.name, listings) if listings.any? { |row| row[:contract] }
    end
  rescue StandardError => e
    Rails.logger.warn("#{exchange.name} catalog: #{e.class}: #{e.message}")
  end
end
