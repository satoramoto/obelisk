require "test_helper"

class PredictionContractTest < ActiveSupport::TestCase
  setup do
    @now = Time.utc(2026, 12, 9, 17, 30)
    @market = Market.create!(exchange: "kalshi", symbol: "KXBTC-26DEC31-B100000",
                             base: "KXBTC-26DEC31-B100000", quote: "USD", asset_class: "prediction")
  end

  test "record! bulk-upserts contract metadata and links matching Market rows" do
    listings = Exchange::Kalshi.new([]).listings(saved("kalshi/markets")["markets"])

    assert_equal 2, PredictionContract.record!("kalshi", listings, now: @now)

    btc = PredictionContract.find_by!(exchange: "kalshi", symbol: "KXBTC-26DEC31-B100000")
    fed = PredictionContract.find_by!(exchange: "kalshi", symbol: "KXFED-26DEC-T425")

    assert_equal @market.id, btc.market_id
    assert_equal "open", btc.status
    assert_not btc.settled?
    assert_nil btc.settlement_decimal

    assert_nil fed.market_id
    assert_predicate fed, :settled?
    assert_equal BigDecimal("1.0"), fed.settlement_decimal
  end

  test "record! updates existing contracts on conflict and returns 0 for empty input" do
    assert_equal 0, PredictionContract.record!("kalshi", [])

    row = { symbol: "KXBTC-26DEC31-B100000", event_id: "KXBTC-26DEC31",
            question: "BTC > 100k?", outcome: "Yes", status: "open" }
    PredictionContract.record!("kalshi", [ row ], now: @now)
    PredictionContract.record!("kalshi", [ row.merge(status: "settled", settlement_price: "0.75") ], now: @now + 60)

    contract = PredictionContract.find_by!(exchange: "kalshi", symbol: "KXBTC-26DEC31-B100000")

    assert_equal 1, PredictionContract.on("kalshi").count
    assert_predicate contract, :settled?
    assert_equal BigDecimal("0.75"), contract.settlement_decimal
  end

  test "scopes filter by exchange, lifecycle status, event and close order" do
    kalshi_rows = [
      { symbol: "K1", event_id: "EVT1", question: "Q1", outcome: "Yes", status: "open", close_at: @now + 2.days },
      { symbol: "K2", event_id: "EVT2", question: "Q2", outcome: "Yes", status: "settled",
        settlement_price: "1.0", close_at: @now + 1.day }
    ]
    PredictionContract.record!("kalshi", kalshi_rows, now: @now)
    PredictionContract.record!("polymarket", [
                                 { symbol: "P1", event_id: "EVT1", question: "Q1", outcome: "No",
                                   status: "open", close_at: @now + 3.days }
                               ], now: @now)

    assert_equal %w[K1 K2], PredictionContract.on("kalshi").pluck(:symbol).sort
    assert_equal %w[K1 P1], PredictionContract.open_contracts.pluck(:symbol).sort
    assert_equal %w[K2], PredictionContract.settled.pluck(:symbol)
    assert_equal %w[K1 P1], PredictionContract.for_event("EVT1").pluck(:symbol).sort
    assert_equal %w[K2 K1 P1], PredictionContract.ordered.pluck(:symbol)
  end

  test "GraphQL PredictionContractType exposes every field with a description" do
    expected = %w[exchange symbol eventId question outcome counterpartSymbol
                  closeAt resolvedAt status settlementPrice market]

    assert_equal expected.sort, Graph::Types::PredictionContractType.fields.keys.sort
    Graph::Types::PredictionContractType.fields.each do |name, field|
      assert_predicate field.description, :present?, "expected description on #{name}"
    end
  end
end
