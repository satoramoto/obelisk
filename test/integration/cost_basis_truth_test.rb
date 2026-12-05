require "test_helper"

# The cost basis pipeline end to end (AGENTS.md, "Data pipelines"): Coinbase's own fills message, through
# Account::Coinbase and Fill, to costBasis in the query API, worked out by hand.
class CostBasisTruthTest < ActiveSupport::TestCase
  test "a buy and a quote-sized sell from Coinbase come out as the gain worked by hand" do
    key = OpenSSL::PKey::EC.generate("prime256v1").to_pem
    Account::Coinbase.new(key_name: "k", private_key: key, transport: lambda { |uri, _|
      saved(uri.path == Account::Coinbase::PERMISSIONS ? "coinbase/key_permissions" : "coinbase/historical_fills")
    }).sync!
    basis = Graph::Schema.execute("{ costBasis { realized openCost openLots { quantity } } }").to_h.dig("data",
                                                                                                        "costBasis")

    # Bought 0.0105 at 95,000 with 3.99 fee: 1,001.49. Sold 500 dollars' worth at 100,000 (0.005) with a
    # 2.00 fee: 498 in, against 1,001.49 × 0.005 / 0.0105 = 476.90 of cost.
    assert_equal "21.1", basis["realized"]
    assert_equal "524.59", basis["openCost"]
    assert_equal [ { "quantity" => "0.0055" } ], basis["openLots"]
  end
end
