require "test_helper"

# Each exchange's catalog read from its saved answer (test/fixtures/files), and saved as Listings.
class CatalogTest < ActiveSupport::TestCase
  def answering(name) = ->(_url) { saved_text(name) }

  test "Coinbase's catalog is its online spot products, with its own asset names" do
    listings = Exchange::Coinbase.new([]).catalog(get: answering("coinbase/products"))

    assert_equal %w[BTC-USD SOL-USD SOLV-USD ETH-EUR], listings.pluck(:symbol)
    assert_equal({ symbol: "ETH-EUR", base: "ETH", quote: "EUR", name: "Ethereum" }, listings.last)
  end

  test "Coinbase's catalog leaves out a product that is another name for a book it lists" do
    listings = Exchange::Coinbase.new([]).catalog(get: answering("coinbase/products"))

    assert_not_includes listings.pluck(:symbol), "BTC-USDC"
  end

  test "Kraken's catalog is its instrument channel's online pairs, spelled as the feed spells them" do
    socket = FakeSocket.new([ saved_text("kraken/instrument_ack"), saved_text("kraken/instrument") ])
    listings = Exchange::Kraken.new([]).catalog(connect: ->(_url) { socket })

    assert_equal [ { method: "subscribe", params: { channel: "instrument", snapshot: true } }.as_json ], socket.written
    assert_equal %w[BTC/USD SOL/USD SOLO/USD], listings.pluck(:symbol)
    assert_equal({ symbol: "BTC/USD", base: "BTC", quote: "USD", name: nil }, listings.first)
    assert_predicate socket, :closed?
  end

  test "Crypto.com's catalog is its tradable currency pairs, not its derivatives" do
    listings = Exchange::CryptoCom.new([]).catalog(get: answering("cryptocom/get_instruments"))

    assert_equal %w[BTC_USD SOLO_USD], listings.pluck(:symbol)
    assert_equal({ symbol: "SOLO_USD", base: "SOLO", quote: "USD", name: nil }, listings.last)
  end

  test "refreshing saves every exchange's listings, and one failing leaves the others saved" do
    get = ->(url) { url.include?("coinbase") ? saved_text("coinbase/products") : raise(Catalog::Error, "503") }
    kraken = FakeSocket.new([ saved_text("kraken/instrument") ])
    result = Catalog.new(get: get, connect: ->(_url) { kraken }).refresh!

    assert_equal [ 4, 3, "Catalog::Error: 503" ], result.values_at("coinbase", "kraken", "cryptocom")
    assert_equal 7, Listing.count
  end
end
