require "test_helper"

class RelativeMovementTest < ActiveSupport::TestCase
  START = Time.utc(2026, 12, 6, 0, 0)
  NOW = START + 70.minutes

  setup do
    watch([ Exchange::Coinbase.new(%w[BTC-USD ETH-USD]) ])
    @btc, @eth = Market.ordered.to_a
    prices = [ 100.0, 10.0 ]
    70.times do |i|
      x = [ 0.001, -0.002, 0.003 ][i % 3]
      prices = [ prices[0] * Math.exp(x), prices[1] * Math.exp(0.0001 + 2 * x + (i == 69 ? 0.05 : 0)) ]
      [ @btc, @eth ].zip(prices).each do |market, price|
        market.candles.create!(interval: 60, opened_at: START + i.minutes,
                               open: price, high: price, low: price, close: price)
      end
    end
  end

  def row = RelativeMovement.new(hours: 2, now: NOW).rows.sole

  test "recovers a known relationship and holds the latest surprise out of the fit" do
    actual = row

    assert_equal "ready", actual.status
    assert_equal [ 70, 69, 68 ], [ actual.matched_minutes, actual.return_samples, actual.training_samples ]
    assert_in_delta 2, actual.beta, 1e-10
    assert_in_delta 1, actual.correlation, 1e-10
    assert_in_delta 500, actual.residual_bps, 1e-9
    assert_in_delta 69.0 / 119, actual.coverage
    assert_equal NOW, actual.latest_at
    assert_equal START + 1.minute, actual.observed_from
  end

  test "relative return uses the price ratio over shared endpoints" do
    actual = row
    expected = ((1 + actual.asset_return_pct / 100) / (1 + actual.benchmark_return_pct / 100) - 1) * 100

    assert_in_delta expected, actual.relative_return_pct
  end

  test "missing minutes remove both adjacent returns and stale data carries a timestamp" do
    @eth.candles.find_by!(opened_at: START + 20.minutes).destroy!
    @eth.candles.find_by!(opened_at: START + 69.minutes).destroy!

    assert_equal 66, row.return_samples
    assert_equal NOW - 1.minute, row.latest_at
    assert_equal "stale", row.status
  end

  test "too little history has no regression estimate" do
    @eth.candles.where(opened_at: (START + 20.minutes)..).destroy_all

    assert_equal "insufficient_history", row.status
    assert_nil row.beta
    assert_nil row.residual_bps
  end

  test "a constant benchmark cannot estimate a beta" do
    @btc.candles.each { |candle| candle.update!(close: 100) }

    assert_equal "constant_benchmark", row.status
    assert_nil row.beta
  end

  test "missing benchmark and invalid windows are handled" do
    assert_empty RelativeMovement.new(benchmark: "ABSENT", now: NOW).rows
    assert_raises(ArgumentError) { RelativeMovement.new(hours: 169) }
  end

  test "the GraphQL entry point reads two statements and exposes the observed result" do
    result = nil
    query = "{ relativeMovement(hours: 2) { symbol beta residualBps coverage trainingSamples } }"
    travel_to NOW do
      assert_queries_count(2) { result = Graph::Schema.execute(query).to_h }
    end

    watch([ Exchange::Coinbase.new((1..20).map { |i| "COIN#{i}-USD" }) ])
    travel_to NOW do
      assert_queries_count(2) { Graph::Schema.execute(query).to_h }
    end

    assert_nil result["errors"]
    actual = result.dig("data", "relativeMovement").sole
    assert_equal "ETH-USD", actual["symbol"]
    assert_in_delta 2, actual["beta"], 1e-10
    assert_in_delta 500, actual["residualBps"], 1e-9
  end
end
