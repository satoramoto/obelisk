require "test_helper"

class AccountSyncTest < ActiveSupport::TestCase
  class InlineWriter
    def ask = yield
  end

  # Real adapters and saved source messages, with no credentials or network.
  def coinbase(fail_fills: false)
    transport = lambda do |uri, _|
      case uri.path
      when Account::Coinbase::PERMISSIONS then saved("coinbase/key_permissions")
      when Account::Coinbase::FILLS
        fill_response(fail_fills)
      when "/v2/accounts" then { "data" => [ { "id" => "a1" } ] }
      when "/v2/accounts/a1/transactions" then { "data" => [ saved("coinbase/retail_transaction") ] }
      end
    end
    Account::Coinbase.new(key_name: "test", private_key: OpenSSL::PKey::EC.generate("prime256v1").to_pem,
                          transport: transport, pause: ->(_) {})
  end

  def fill_response(failing)
    raise Account::Error, "HTTP 503" if failing

    saved("coinbase/historical_fills")
  end

  test "missing keys are visible and do not read private APIs" do
    # InlineWriter stands in for the serial writer, so never multiplex one PG connection across fibers.
    [ Account::Coinbase, Account::Kraken ].each do |adapter|
      result = AccountSync.sync!(env: {}, writer: InlineWriter.new, adapters: [ adapter ])
      assert_equal [ 0 ], result.values
    end
    assert_equal(%w[not_connected not_connected], AccountSync.statuses({}).map { |row| row[:state] })
  end

  test "a failed fill source still imports regular purchases and a later retry completes without duplication" do
    row = AccountSync.create!(venue: "coinbase")
    assert_equal "Exchange fills: HTTP 503", row.import(coinbase(fail_fills: true), InlineWriter.new)
    assert_equal "failed", row.reload.state
    assert_nil row.last_synced_at
    assert_equal 1, AccountTransaction.count
    assert_equal 2, row.import(coinbase, InlineWriter.new)
    assert_equal "complete", row.reload.state
    assert row.last_synced_at
    assert_nil row.error
    assert_equal 1, AccountTransaction.count
    assert_equal 2, Fill.count
    assert_equal 0, row.import(coinbase, InlineWriter.new)
  end

  test "malformed key errors never save the key JSON in status" do
    row = AccountSync.create!(venue: "coinbase")
    row.read_account(Account::Coinbase, { "COINBASE_KEY" => 'privateKey: "secret-test-value"' }, InlineWriter.new)

    assert_equal "failed", row.reload.state
    assert_not_includes row.error, "secret-test-value"
    assert_match(/JSON::ParserError/, row.error)
  end

  test "disconnecting retains saved history and successful import time" do
    row = AccountSync.create!(venue: "coinbase")
    row.import(coinbase, InlineWriter.new)
    before = row.last_synced_at
    row.read_account(Account::Coinbase, {}, InlineWriter.new)

    assert_equal before, row.reload.last_synced_at
    assert_equal 2, Fill.count
    assert_equal 1, AccountTransaction.count
    assert_equal "not_connected", row.state
  end
  test "a partial newest-first import retries the unread older pages before advancing its checkpoint" do
    row = AccountSync.create!(venue: "coinbase")
    responses = [ saved("coinbase/historical_fills").merge("cursor" => "older"), Account::Error.new("HTTP 503") ]
    account = paged_coinbase(responses)
    row.import(account, InlineWriter.new)
    assert_equal "failed", row.reload.state
    assert_equal 2, row.fills_added
    assert_nil row.fills_through

    responses.concat([ saved("coinbase/historical_fills").merge("cursor" => "older"), { "fills" => [] } ])
    row.import(account, InlineWriter.new)
    assert_equal "complete", row.reload.state
    assert_equal 2, Fill.count
    assert_equal Fill.newest("coinbase"), row.fills_through
    assert_nil URI.decode_www_form(@fill_queries[2]).to_h["start_sequence_timestamp"]
  end

  def paged_coinbase(responses)
    @fill_queries = []
    transport = lambda do |uri, _|
      next saved("coinbase/key_permissions") if uri.path == Account::Coinbase::PERMISSIONS
      next({ "data" => [] }) if uri.path == "/v2/accounts"

      @fill_queries << uri.query
      response = responses.shift
      raise response if response.is_a?(Exception)

      response
    end
    Account::Coinbase.new(key_name: "test", private_key: OpenSSL::PKey::EC.generate("prime256v1").to_pem,
                          transport: transport, pause: ->(_) {})
  end
end
