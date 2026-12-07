require "test_helper"

class AccountHistoryTest < ActiveSupport::TestCase
  def fill(id: "f1", side: "buy", venue: "coinbase", at: Time.utc(2026, 12, 1))
    Fill.create!(venue: venue, fill_id: id, symbol: "ETH-USD", base: "ETH", quote: "USD", side: side,
                 quantity: "0.123456789012345678", price: "2000", fee: "0", executed_at: at, message: {})
  end

  def retail(id: "t1", status: "completed")
    AccountTransaction.create!(account_id: "account", transaction_id: id, kind: "sell", status: status,
                               currency: "BTC", amount: "-0.002", native_currency: "USD", native_amount: "-195.25",
                               executed_at: Time.utc(2026, 12, 2), message: {})
  end

  test "combines distinct private sources in time order without guessing a retail price or fee" do
    fill
    retail
    entries = AccountHistory.new.entries

    assert_equal %w[coinbase_app advanced_trade], entries.map(&:source)
    assert_equal BigDecimal("0.002"), entries.first.quantity
    assert_equal BigDecimal("195.25"), entries.first.value
    assert_nil entries.first.price
    assert_nil entries.first.fee
    assert_equal BigDecimal("246.913578024691356"), entries.last.value
    assert_equal %w[reported calculated], entries.map(&:value_kind)
    assert entries.all?(&:readonly?)
  end

  test "filters venue, side and currency before paginating" do
    fill
    fill(id: "f2", venue: "kraken", side: "sell")
    retail
    history = AccountHistory.new(venue: "coinbase", side: "sell", query: "btc", limit: 1, page: 9)

    assert_equal 1, history.total
    assert_equal 1, history.current_page
    assert_equal "coinbase_app", history.entries.first.source
    assert_empty AccountHistory.new(query: "%").entries
  end

  test "empty and out of range pages remain bounded" do
    history = AccountHistory.new(limit: 100_000, page: -20)

    assert_equal 100, history.limit
    assert_equal 1, history.current_page
    assert_empty history.entries
  end

  test "refreshing a pending regular purchase updates its status without adding another record" do
    row = retail(status: "pending").attributes.except("id", "created_at", "updated_at")
    row["status"] = "completed"

    assert_equal 0, AccountTransaction.record!([ row ])
    assert_equal "completed", AccountHistory.new.entries.first.status
    assert_equal 1, AccountTransaction.count
  end
end
