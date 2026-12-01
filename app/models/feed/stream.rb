require "timeout"

# One exchange's feed, run as a fiber in the feeds process's reactor: connect, subscribe, then read
# each message into the Tape until the connection fails, and connect again after a back-off. A
# connection that hears nothing for STALE seconds is given up on, and so is one that misses a
# sequence (Exchange::Gap): the next connection starts from fresh snapshots.
class Feed::Stream
  BACK_OFF = [ 1, 2, 4, 8, 15, 30 ].freeze
  # Every exchange here sends something at least every 30 seconds, heartbeats included.
  STALE = 45

  attr_reader :exchange, :sessions

  def initialize(exchange, tape:, connect: WebSocketConnection.method(:connect), clock: Feed::Clock.new)
    @exchange = exchange
    @tape = tape
    @connect = connect
    @clock = clock
    @failures = 0
    @sessions = 0
  end

  # Runs until the reactor stops its fiber. `sessions`: stop after this many connections (tests).
  def run(sessions: nil)
    until sessions && @sessions >= sessions
      @sessions += 1
      begin
        session
      rescue StandardError => e
        failed(e)
      end
    end
  end

  private

  def session
    socket = open
    loop { hear(socket, Timeout.timeout(STALE, WebSocketConnection::Error, "no message in #{STALE} seconds") { socket.read }) }
  ensure
    socket&.close
  end

  def open
    exchange.reset!
    socket = @connect.call(exchange.url)
    @tape.connected(exchange.name, at: @clock.now)
    subscribe(socket)
    socket
  end

  def subscribe(socket)
    @clock.rest(exchange.settle) if exchange.settle.positive?
    exchange.subscriptions.each { |subscription| socket.write_text(JSON.generate(subscription)) }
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
