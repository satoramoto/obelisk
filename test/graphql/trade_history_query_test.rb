require "test_helper"

class TradeHistoryQueryTest < ActiveSupport::TestCase
  QUERY = <<~GRAPHQL.freeze
    { tradeHistory { total currentPage pages accounts { venue state connected } entries {
      id venue source side status quantity price fee feeCurrency value valueKind executedAt
    } } }
  GRAPHQL

  def import_purchase
    transport = lambda do |uri, _|
      case uri.path
      when Account::Coinbase::PERMISSIONS then saved("coinbase/key_permissions")
      when "/v2/accounts" then { "data" => [ { "id" => "a1" } ] }
      when "/v2/accounts/a1/transactions" then { "data" => [ saved("coinbase/retail_transaction") ] }
      else flunk "Unexpected request #{uri.path}"
      end
    end
    Account::Coinbase.new(key_name: "test", private_key: OpenSSL::PKey::EC.generate("prime256v1").to_pem,
                          transport: transport, pause: ->(_) {}).sync_transactions!
  end

  test "the retail source reaches GraphQL exactly without guessed fees or execution price, once after repeat imports" do
    assert_equal 1, import_purchase
    assert_equal 0, import_purchase
    result = Graph::Schema.execute(QUERY).to_h
    assert_nil result["errors"]
    history = result.dig("data", "tradeHistory")
    row = history["entries"].sole

    assert_equal 1, history["total"]
    assert_equal "0.001234567890123456", row["quantity"]
    assert_equal "123.45", row["value"]
    assert_equal "reported", row["valueKind"]
    assert_equal "coinbase_app", row["source"]
    assert_nil row["fee"]
    assert_nil row["price"]
    assert_equal "2026-12-01T12:34:56Z", row["executedAt"]
    assert_equal saved("coinbase/retail_transaction"), AccountTransaction.sole.message
  end

  test "paging and connection status cost three statements for one record or two hundred" do
    import_purchase
    few = statements { Graph::Schema.execute(QUERY) }
    rows = 200.times.map do |n|
      AccountTransaction.read("a1", saved("coinbase/retail_transaction").merge("id" => "extra#{n}"))
    end
    AccountTransaction.record!(rows)
    many = statements { Graph::Schema.execute(QUERY) }

    assert_equal 3, few.size
    assert_equal few.size, many.size
    result = Graph::Schema.execute(QUERY).to_h
    assert_equal 201, result.dig("data", "tradeHistory", "total")
    assert_equal 50, result.dig("data", "tradeHistory", "entries").size
  end

  def statements(&)
    seen = []
    counter = lambda { |*, payload|
      seen << payload[:sql] if payload[:name] != "SCHEMA" && payload[:sql].start_with?("SELECT")
    }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &)
    seen
  end
end
