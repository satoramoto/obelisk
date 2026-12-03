require "test_helper"

class AccountTest < ActiveSupport::TestCase
  test "only exchanges whose keys are in the environment are synced" do
    assert_empty Account.configured({})
    assert_equal [ "kraken" ],
                 Account.configured("KRAKEN_API_KEY" => "k", "KRAKEN_PRIVATE_KEY" => "c2VjcmV0").map(&:venue)
  end

  test "one account failing leaves the others' result" do
    broken = Struct.new(:venue) { def sync! = raise(Account::Error, "no") }.new("coinbase")
    fine = Struct.new(:venue) { def sync! = 4 }.new("kraken")

    assert_equal({ "coinbase" => "Account::Error: no", "kraken" => 4 }, Account.sync!([ broken, fine ]))
  end
end
