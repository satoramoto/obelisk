require "timeout"

# One exchange's feed, run as a fiber in the feeds process's reactor: connect, subscribe, then read
# each message into the Tape until the connection fails, and connect again after a back-off. A
# connection that hears nothing for STALE seconds is given up on, and so is one that misses a
# sequence (Exchange::Gap): the next connection starts from fresh snapshots.
class Feed::Stream
  BACK_OFF = [ 1, 2, 4, 8, 15, 30 ].freeze
  # Every exchange here sends something at least every 30 seconds, heartbeats included.
  STALE = 45
  # How long a feed with no market to hear waits before looking again.
  IDLE = 1

  attr_reader :exchange, :sessions

  def initialize(exchange, tape:, connect: WebSocketConnection.method(:connect), clock: Feed::Clock.new)
    @exchange = exchange
    @tape = tape
    @connect = connect
    @clock = clock
    @failures = 0
    @sessions = 0
  end

  # Runs until the reactor stops its fiber. `sessions`: stop after this many connections (tests). A
  # feed with no market to hear does not connect; it waits for one (`retune`).
  def run(sessions: nil)
    until sessions && @sessions >= sessions
      next @clock.rest(IDLE) if exchange.symbols.empty?

      @sessions += 1
      connected
    end
  end

  # Moves the feed to `symbols`: on an open connection, subscribes to the markets added and
  # unsubscribes from those removed, without reconnecting; a connection opened later subscribes to all
  # of them. With none left, the connection is closed. Called from another fiber in the reactor.
  def retune(symbols)
    added = symbols - exchange.symbols
    removed = exchange.symbols - symbols
    return if added.empty? && removed.empty?

    exchange.symbols = symbols
    @tape.forget(removed.map { |symbol| [ exchange.name, symbol ] })
    move(added, removed) if @socket
  end

  private

  def move(added, removed)
    return @socket.close if exchange.symbols.empty?

    send_all(exchange.unsubscribe(removed) + exchange.subscribe(added))
  end

  def connected
    session
  rescue StandardError => e
    # A connection closed because the feed has nothing left to hear is not a failure.
    failed(e) unless exchange.symbols.empty?
  end

  def session
    @socket = open
    loop { hear(@socket, Timeout.timeout(STALE, WebSocketConnection::Error, "no message in #{STALE} seconds") { @socket.read }) }
  ensure
    @socket&.close
    @socket = nil
  end

  def open
    exchange.reset!
    socket = connect_socket
    @tape.connected(exchange.name, at: @clock.now)
    subscribe(socket)
    socket
  end

  def connect_socket
    headers = exchange.respond_to?(:ws_headers) ? exchange.ws_headers : {}
    headers.any? ? @connect.call(exchange.url, headers: headers) : @connect.call(exchange.url)
  end

  def subscribe(socket)
    @clock.rest(exchange.settle) if exchange.settle.positive?
    send_all(exchange.subscriptions, socket)
  end

  def send_all(messages, socket = @socket)
    messages.each { |message| socket.write_text(JSON.generate(message)) }
  end

  def hear(socket, text)
    message = JSON.parse(text)
    reply = exchange.answer(message)
    socket.write_text(JSON.generate(reply)) if reply
    events = exchange.read(message)
    @failures = 0
    @tape.heard(exchange.name, events, at: @clock.now)
  end

  def failed(error)
    @tape.failed(exchange.name, error, at: @clock.now)
    Rails.logger.warn("#{exchange.name} feed: #{error.class}: #{error.message}")
    @clock.rest(BACK_OFF[[ @failures, BACK_OFF.size - 1 ].min])
    @failures += 1
  end
end
