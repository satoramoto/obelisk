require "test_helper"

class PairCatalogTest < ActiveSupport::TestCase
  setup do
    Listing.list!("coinbase", [ { symbol: "SOL-USD", base: "SOL", quote: "USD", name: "Solana" },
                                { symbol: "SOLV-USD", base: "SOLV", quote: "USD", name: "Solv Protocol" },
                                { symbol: "SOL-EUR", base: "SOL", quote: "EUR", name: "Solana" } ])
    Listing.list!("kraken", [ { symbol: "SOL/USD", base: "SOL", quote: "USD", name: nil },
                              { symbol: "SOLO/USD", base: "SOLO", quote: "USD", name: nil } ])
    Listing.list!("cryptocom", [ { symbol: "SOLO_USD", base: "SOLO", quote: "USD", name: nil } ])
  end

  test "one row a pair, with the venues that list it: watched first, then the base asked for, then most venues" do
    rows = PairCatalog.new(query: "sol", quote: "USD", watched: %w[SOLV-USD]).rows

    assert_equal([
                   [ "SOLV-USD", "Solv Protocol", %w[CB], true ],
                   [ "SOL-USD", "Solana", %w[CB KR], false ],
                   [ "SOLO-USD", "SOLO", %w[KR CDC], false ]
                 ], rows.map { |row| row.to_h.values })
  end

  test "searches one quote currency, or all of them" do
    assert_equal %w[SOL-EUR], PairCatalog.new(query: "", quote: "EUR", watched: []).rows.map(&:symbol)
    assert_equal 4, PairCatalog.new(query: "", quote: "All", watched: []).size
  end
end
