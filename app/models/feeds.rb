require "async"

# The feeds process (bin/feeds): one Async reactor on one thread, each exchange's Feed::Stream a fiber
# in it, and a fiber that drains the Tape to the Tape::Writer every FLUSH seconds. The streams'
# sockets yield to each other while they wait, so three exchanges cost one thread; only the writer has
# a thread of its own.
class Feeds
  FLUSH = 1

  attr_reader :exchanges, :tape

  def self.configured = new(Market.configured.map { |name, symbols| Exchange.named(name, symbols) })

  def initialize(exchanges, connect: WebSocketConnection.method(:connect), clock: Feed::Clock.new)
    @exchanges = exchanges
    @connect = connect
    @clock = clock
    @tape = Tape.new(depths: exchanges.to_h { |exchange| [ exchange.name, exchange.try(:depth) ] })
    @stop = false
  end

  # Safe from a signal handler: it only sets a flag the flushing fiber reads.
  def stop! = @stop = true
  def stopping? = @stop

  # Runs until stop! (or, in tests, for `flushes` drains), then saves what is in hand.
  def run(flushes: nil)
    Market.watch!(exchanges)
    writer = Tape::Writer.new.start
    Sync { |task| react(task, writer, flushes) }
  ensure
    writer&.<<(tape.drain(@clock.now))
    writer&.stop
  end

  private

  def react(task, writer, flushes)
    streams = exchanges.map { |exchange| task.async { Feed::Stream.new(exchange, tape: tape, connect: @connect, clock: @clock).run } }
    count = 0
    until stopping? || (flushes && count >= flushes)
      sleep FLUSH
      writer << tape.drain(@clock.now)
      count += 1
    end
    streams.each(&:stop)
  end
end
