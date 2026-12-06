require "test_helper"

class PairMovementQueryTest < ActiveSupport::TestCase
  setup do
    @now = Time.utc(2026, 12, 6, 12)
    watch([ Exchange::Coinbase.new(%w[BTC-USD ETH-USD]) ])
    Market.on("coinbase").ordered.each_with_index do |market, coin|
      4.times do |i|
        price = 100 + i * (coin + 1)
        market.candles.create!(interval: 60, opened_at: @now - (4 - i).minutes,
                               open: price, high: price, low: price, close: price)
      end
    end
  end

  test "the query gives exact observed returns, transition counts and null gaps in two reads" do
    result = nil
    travel_to(@now) { assert_queries_count(2) { result = Graph::Schema.execute(query).to_h } }
    data = result.dig("data", "pairMovement")

    assert_nil result["errors"]
    assert_equal 60, data["seconds"]
    assert_equal %w[BTC-USD ETH-USD], data["symbols"]
    assert_in_delta (Math.log(106.0 / 104) - Math.log(103.0 / 102)) * 10_000,
                    data["matrix"][1]["cells"][0]["returnBps"], 1e-9
    assert_equal 3, data["chain"]["samples"]
    assert_equal 2, data["chain"]["transitions"]
    assert_nil data["chain"]["timeline"].first["returnBps"]
    assert_equal 3, data["chain"]["history"].size
    assert_equal data["chain"]["timeline"].last(3), data["chain"]["history"]
  end

  test "invalid resolution and pair selection give documented query errors" do
    invalid = Graph::Schema.execute(query.sub('interval: "1m"', 'interval: "nonsense"')).to_h
    same = Graph::Schema.execute(query.sub('asset: "ETH-USD"', 'asset: "BTC-USD"')).to_h

    assert_match(/Unsupported candle interval/, invalid["errors"].first["message"])
    assert_match(/two different watched markets/, same["errors"].first["message"])
  end

  private

  def query
    <<~GRAPHQL
      { pairMovement(interval: "1m", hours: 1) {
        seconds symbols matrix { symbol cells { benchmark returnBps } }
        chain(asset: "ETH-USD", benchmark: "BTC-USD") {
          samples transitions rows { state count cells { state count probability } }
          timeline { at state returnBps }
          history { at state returnBps }
        }
      } }
    GRAPHQL
  end
end
