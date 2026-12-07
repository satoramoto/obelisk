require "test_helper"

class Account::CoinbaseRetailTest < ActiveSupport::TestCase
  def purchase(id: "purchase", status: "completed")
    saved("coinbase/retail_transaction").merge("id" => id, "status" => status)
  end

  def account(responses)
    @paths = []
    @queries = []
    @pauses = []
    transport = lambda do |uri, _request|
      @paths << uri.path
      @queries << uri.query
      responses.fetch(uri.path).shift
    end
    Account::Coinbase.new(key_name: "key", private_key: OpenSSL::PKey::EC.generate("prime256v1").to_pem,
                          transport: transport, pause: ->(seconds) { @pauses << seconds })
  end

  test "reads zero-balance accounts and pages, preserving retail amounts and excluding duplicate Advanced fills" do
    first = purchase
    responses = {
      Account::Coinbase::PERMISSIONS => [ { "can_trade" => false, "can_transfer" => false } ],
      "/v2/accounts" => [ { "data" => [ { "id" => "a1", "balance" => { "amount" => "0" } } ] } ],
      "/v2/accounts/a1/transactions" => [
        { "data" => [ first, first.merge("type" => "advanced_trade_fill") ],
          "pagination" => { "next_uri" => "/v2/accounts/a1/transactions?starting_after=purchase" } },
        { "data" => [ purchase(id: "second", status: "pending") ] }
      ]
    }

    assert_equal 2, account(responses).sync_transactions!
    assert_equal BigDecimal("0.001234567890123456"), AccountTransaction.first.amount
    assert_equal first, AccountTransaction.first.message
    assert_equal 2, @paths.count("/v2/accounts/a1/transactions")
    assert_empty Fill.all
  end

  test "rejects a cursor to a different origin without sending credentials there" do
    responses = {
      Account::Coinbase::PERMISSIONS => [ { "can_trade" => false, "can_transfer" => false } ],
      "/v2/accounts" => [ { "data" => [], "pagination" => { "next_uri" => "https://example.org/steal" } } ]
    }

    assert_raises(Account::Error) { account(responses).sync_transactions! }
    assert_equal [ Account::Coinbase::PERMISSIONS, "/v2/accounts" ], @paths
  end
  test "refuses a trade-capable key before requesting regular app transactions" do
    responses = { Account::Coinbase::PERMISSIONS => [ { "can_trade" => true, "can_transfer" => false } ] }
    assert_raises(Account::Error) { account(responses).sync_transactions! }
    assert_equal [ Account::Coinbase::PERMISSIONS ], @paths
  end

  test "follows account pagination even after an empty page and limits every v2 request" do
    responses = {
      Account::Coinbase::PERMISSIONS => [ { "can_trade" => false, "can_transfer" => false } ],
      "/v2/accounts" => [
        { "data" => [], "pagination" => { "next_uri" => "/v2/accounts?starting_after=old" } },
        { "data" => [ { "id" => "a2" } ] }
      ],
      "/v2/accounts/a2/transactions" => [ { "data" => [ purchase ] } ]
    }
    assert_equal 1, account(responses).sync_transactions!
    assert_equal 2, @paths.count("/v2/accounts")
    assert_equal "a2", AccountTransaction.sole.account_id
    assert(@queries.drop(1).all? { |query| URI.decode_www_form(query).to_h["limit"] == "100" })
    assert_equal [ Account::Coinbase::Retail::RETAIL_PAUSE ] * 3, @pauses
  end

  test "rejects repeated history cursors instead of looping forever" do
    responses = {
      Account::Coinbase::PERMISSIONS => [ { "can_trade" => false, "can_transfer" => false } ],
      "/v2/accounts" => [ { "data" => [], "pagination" => { "next_uri" => "/v2/accounts" } } ]
    }
    assert_raises(Account::Error) { account(responses).sync_transactions! }
    assert_equal 1, @paths.count("/v2/accounts")
  end
end
