require "test_helper"

class ListingTest < ActiveSupport::TestCase
  def row(symbol, base, quote, name = nil) = { symbol: symbol, base: base, quote: quote, name: name }

  test "a catalog read adds and updates an exchange's listings and removes what it no longer lists" do
    Listing.record!("coinbase", [ row("BTC-USD", "BTC", "USD"), row("OLD-USD", "OLD", "USD") ])
    Listing.record!("kraken", [ row("BTC/USD", "BTC", "USD") ])
    Listing.record!("coinbase", [ row("BTC-USD", "BTC", "USD", "Bitcoin"), row("SOL-USD", "SOL", "USD") ])

    assert_equal %w[BTC-USD SOL-USD], Listing.on("coinbase").order(:symbol).pluck(:symbol)
    assert_equal "Bitcoin", Listing.find_by(symbol: "BTC-USD").name
    assert_equal 1, Listing.on("kraken").count
  end

  test "an empty catalog is a failed read: it removes nothing" do
    Listing.record!("coinbase", [ row("BTC-USD", "BTC", "USD") ])

    assert_equal 0, Listing.record!("coinbase", [])
    assert_equal 1, Listing.count
  end

  test "searching matches the base or the asset's name, in any case, and the quote" do
    Listing.record!("coinbase", [ row("SOL-USD", "SOL", "USD", "Solana"), row("SOL-EUR", "SOL", "EUR", "Solana"),
                                  row("JTO-USD", "JTO", "USD", "Jito Solana") ])

    assert_equal %w[JTO-USD SOL-USD], Listing.matching("solana").quoted_in("usd").order(:symbol).pluck(:symbol)
    assert_equal 3, Listing.matching(" ").quoted_in(nil).count
    assert_empty Listing.matching("100%")
  end
end
