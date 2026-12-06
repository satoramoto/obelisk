require "test_helper"

class Desk::RelativeTest < ActiveSupport::TestCase
  setup do
    @now = Time.utc(2026, 12, 6, 12, 0)
    watch([ Exchange::Coinbase.new(%w[BTC-USD ETH-USD]) ])
    markets = Market.ordered.to_a
    70.times do |index|
      markets.each_with_index do |market, coin|
        price = 100.0 + index * (coin + 1)
        market.candles.create!(interval: 60, opened_at: @now - (70 - index).minutes,
                               open: price, high: price, low: price, close: price)
      end
    end
  end

  test "the Desk shows the same observed performance as the GraphQL query" do
    travel_to @now do
      panel = Desk.new({ "relative-period" => "6H" }).relative
      query = "{ relativeMovement(hours: 6) { symbol status relativeReturnPct coverage observedTo beta correlation } }"
      result = Part.normalize(Graph::Schema.execute(query).to_h.dig("data", "relativeMovement").sole)

      assert_equal result, panel[:rows].sole.slice(*result.keys)
      assert_equal "6H", panel[:period]
      assert_in_delta 69.0 / 359, panel[:rows].sole[:coverage]
    end
  end

  test "period choices are bounded and expansion keeps the analysis panel" do
    assert_equal "24H", Desk.new({ "relative-period" => "invalid" }).relative[:period]
    panel = Desk.new({ "relative-period" => "7D", "expand" => "relative" }, now: @now).expanded

    assert_equal Widgets::RelativeMovement, panel.first
    assert_equal "7D", panel.last[:period]
    assert_equal Desk::FULL_W, panel.last[:width]
  end

  test "reading the panel costs two statements as the watchlist grows" do
    assert_queries_count(2) { Desk::Relative.new("24H", now: @now).props }
    watch([ Exchange::Coinbase.new((1..20).map { |i| "COIN#{i}-USD" }) ])

    assert_queries_count(2) { Desk::Relative.new("24H", now: @now).props }
  end

  test "a missing watched benchmark gives the panel its empty state" do
    Watch.stop!("BTC", "USD")

    assert_empty Desk::Relative.new("24H", now: @now).props[:rows]
  end

  test "the Desk refreshes stale status at a minute boundary even without feed writes" do
    before = Desk.new({}, now: @now).version

    assert_equal before, Desk.new({}, now: @now + 30.seconds).version
    assert_not_equal before, Desk.new({}, now: @now + 1.minute).version
  end
end
