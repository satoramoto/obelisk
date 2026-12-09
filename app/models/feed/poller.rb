# Sibling to Feed::Stream for exchanges whose live feed polls REST instead of holding a WebSocket
# (exchange.polling? == true, e.g. keyless Kalshi). Polls every `exchange.poll_interval` seconds,
# hands events to the Tape, backs off on failures, and retunes watched symbols without restarting.
class Feed::Poller
  BACK_OFF = [ 1, 2, 4, 8, 15, 30 ].freeze
  DEFAULT_INTERVAL = 2
  IDLE = 1

  attr_reader :exchange, :polls

  def initialize(exchange, tape:, get: Catalog.method(:get), clock: Feed::Clock.new)
    @exchange = exchange
    @tape = tape
    @get = get
    @clock = clock
    @failures = 0
    @polls = 0
    @connected = false
  end

  # Runs until the reactor stops its fiber. `polls`: stop after this many poll attempts (tests).
  def run(polls: nil)
    until polls && @polls >= polls
      next @clock.rest(IDLE) if exchange.symbols.empty?

      @polls += 1
      step
    end
  end

  # Moves the poller to `symbols`, forgetting removed markets from the Tape without restarting.
  def retune(symbols)
    added = symbols - exchange.symbols
    removed = exchange.symbols - symbols
    return if added.empty? && removed.empty?

    exchange.symbols = symbols
    @tape.forget(removed.map { |symbol| [ exchange.name, symbol ] })
  end

  private

  def step
    events = exchange.poll(get: @get)
    connect_if_needed
    @failures = 0
    @tape.heard(exchange.name, events, at: @clock.now)
    @clock.rest(interval)
  rescue StandardError => e
    @connected = false
    failed(e) unless exchange.symbols.empty?
  end

  def connect_if_needed
    return if @connected

    @connected = true
    @tape.connected(exchange.name, at: @clock.now)
  end

  def interval
    exchange.respond_to?(:poll_interval) ? exchange.poll_interval : DEFAULT_INTERVAL
  end

  def failed(error)
    @tape.failed(exchange.name, error, at: @clock.now)
    Rails.logger.warn("#{exchange.name} poller: #{error.class}: #{error.message}")
    @clock.rest(BACK_OFF[[ @failures, BACK_OFF.size - 1 ].min])
    @failures += 1
  end
end
