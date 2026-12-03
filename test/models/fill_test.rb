require "test_helper"

class FillTest < ActiveSupport::TestCase
  def fill(**changes)
    Fill.new({ venue: "kraken", fill_id: "TXID-1", symbol: "XBT/USD", base: "BTC", quote: "USD", side: "buy",
               quantity: "0.123456789012345678", price: "96512.33", fee: "0.25", executed_at: Time.current,
               message: { "ordertxid" => "O-1" } }.merge(changes))
  end

  test "amounts come back exactly as saved, never through a float" do
    saved = fill.tap(&:save!).reload

    assert_equal BigDecimal("0.123456789012345678"), saved.quantity
    assert_equal BigDecimal("96512.33"), saved.price
  end

  test "a buy's cost has its fee added; a sell's proceeds have it taken off" do
    assert_equal BigDecimal("100.25"), fill(quantity: "1", price: "100").cost
    assert_equal BigDecimal("99.75"), fill(quantity: "1", price: "100", side: "sell").proceeds
  end

  test "a fee in the base moves the base, not the dollars" do
    buy = fill(quantity: "1", price: "100", fee: "0.01", fee_asset: "BTC")
    sell = fill(quantity: "1", price: "100", fee: "0.01", fee_asset: "BTC", side: "sell")

    assert_equal [ BigDecimal("0.99"), BigDecimal("100") ], [ buy.base_moved, buy.cost ]
    assert_equal BigDecimal("1.01"), sell.base_moved
  end

  test "a fill is one row per exchange's fill id" do
    fill.save!

    assert_raises(ActiveRecord::RecordNotUnique) { fill.save!(validate: false) }
  end

  test "only known exchanges and sides, with quantities above zero" do
    assert_not fill(venue: "binance").valid?
    assert_not fill(side: "short").valid?
    assert_not fill(quantity: "0").valid?
  end
end
