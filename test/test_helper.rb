ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    parallelize(workers: 2)

    # A saved exchange message from test/fixtures/files, parsed as the feed parses it.
    def saved(name) = ::JSON.parse(file_fixture("#{name}.json").read)
    def saved_text(name) = file_fixture("#{name}.json").read

    # Stands in for a WebSocketConnection: answers `read` with the texts given, in order, then ends the
    # connection as a server would; keeps what was written.
    class FakeSocket
      attr_reader :written

      def initialize(texts, ending: WebSocketConnection::Closed.new("closed by the server (1000)"))
        @texts = texts.dup
        @ending = ending
        @written = []
        @closed = false
      end

      def read
        raise @ending if @texts.empty?

        text = @texts.shift
        text.is_a?(Exception) ? raise(text) : text
      end

      def write_text(text) = @written << ::JSON.parse(text)
      def close = @closed = true
      def closed? = @closed
    end

    # Stands in for Feed::Clock: a fixed time, and the rests asked for kept instead of slept.
    class FakeClock
      attr_accessor :now
      attr_reader :rests

      def initialize(now)
        @now = now
        @rests = []
      end

      def rest(seconds) = @rests << seconds
    end

    # Sets a constant for the block, as a test needs a shorter wait than the process uses.
    def stub_const(owner, name, value)
      old = owner.const_get(name)
      owner.send(:remove_const, name)
      owner.const_set(name, value)
      yield
    ensure
      owner.send(:remove_const, name)
      owner.const_set(name, old)
    end

    # Watches each exchange's markets, as the feeds and the pair browser do: a market row each, and
    # their pairs on the watchlist. The markets' ids, as the Tape keys them.
    def watch(exchanges)
      Market.watch!(exchanges)
      exchanges.each { |exchange| exchange.symbols.each { |symbol| Watch.start!(*exchange.pair(symbol)) } }
      Market.ids_by_key
    end
  end
end
