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

    def watch(exchanges)
      Market.watch!(exchanges)
      Market.ids_by_key
    end
  end
end
