require "test_helper"

# The feeds process following the watchlist and reading the catalogs, in its reactor: what it
# subscribes to on an open connection, and what it saves through the writer's thread.
class FeedsTest < ActiveSupport::TestCase
  # A connection that stays open, hearing a heartbeat every few milliseconds; it keeps what is sent.
  class OpenSocket < FakeSocket
    def read
      raise WebSocketConnection::Closed, "closed" if closed?

      sleep 0.01
      '{"channel":"heartbeat"}'
    end
  end

  # Stands in for Catalog: each exchange's listings as given.
  Catalog = Struct.new(:listings) do
    def read(exchange) = listings.fetch(exchange.name)
  end

  setup do
    @socket = OpenSocket.new([])
    @kraken = Exchange::Kraken.new(%w[BTC/USD])
  end

  def run_feeds(**following)
    stub_const(Feeds, :FLUSH, 0.05) do
      stub_const(Feeds, :WATCH, 0.02) do
        Feeds.new([ @kraken ], connect: ->(_url) { @socket }, clock: FakeClock.new(Time.current), **following)
             .run(flushes: 4)
      end
    end
  end

  test "a pair watched while the feeds run is subscribed on the open connection, with its market saved first" do
    reads = 0
    run_feeds(watchlist: -> { { "kraken" => (reads += 1) > 2 ? %w[BTC/USD SOL/USD] : %w[BTC/USD] } })

    tickers = @socket.written.select { |sent| sent.dig("params", "channel") == "ticker" }
    assert_equal([ %w[subscribe BTC/USD], %w[subscribe SOL/USD] ], tickers.map do |sent|
      [ sent["method"], *sent.dig("params", "symbol") ]
    end)
    assert Market.exists?(exchange: "kraken", symbol: "SOL/USD", base: "SOL", quote: "USD")
  end

  test "an unchanged watchlist sends nothing more" do
    run_feeds(watchlist: -> { { "kraken" => %w[BTC/USD] } })

    assert_equal 3, @socket.written.size
  end

  test "an exchange the engine hears is not streamed, and its catalog is still read" do
    listings = [ { symbol: "BTC/USD", base: "BTC", quote: "USD", name: nil } ]
    run_feeds(catalog: Catalog.new({ "kraken" => listings }), engine: %w[kraken])

    assert_empty @socket.written
    assert_equal [ %w[kraken BTC/USD] ], Listing.pluck(:exchange, :symbol)
  end

  test "each exchange's catalog is read and saved as its listings" do
    listings = [ { symbol: "BTC/USD", base: "BTC", quote: "USD", name: nil } ]
    run_feeds(catalog: Catalog.new({ "kraken" => listings }))

    assert_equal [ %w[kraken BTC/USD] ], Listing.pluck(:exchange, :symbol)
  end
end
