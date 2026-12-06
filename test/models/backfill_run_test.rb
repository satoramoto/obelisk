require "test_helper"

class BackfillRunTest < ActiveSupport::TestCase
  setup do
    @run = BackfillRun.begin!([ Exchange::Coinbase.new(%w[BTC-USD ETH-USD SOL-USD]),
                                Exchange::Kraken.new(%w[BTC/USD SOL/USD]) ],
                              from: 3.days.ago, to: Time.current)
  end

  test "market priority applies at the next claim and preserves an active read" do
    assert_equal "BTC-USD", @run.claim!("coinbase")
    @run.prioritize!(market: "CB:SOL-USD")
    assert_equal "SOL-USD", @run.claim!("coinbase")
    assert_equal "BTC/USD", @run.claim!("kraken")
    assert_equal "ETH-USD", @run.claim!("coinbase")
    assert_nil @run.claim!("coinbase")
  end

  test "pair priority moves every queued venue and preserves counters written by another instance" do
    other = BackfillRun.find(@run.id)
    @run.claim!("coinbase")
    result = Backfill::Result.new("coinbase", "BTC-USD")
    result.fetched = 42
    @run.record!(result)
    other.prioritize!(pair: "SOL-USD")
    assert_equal "SOL-USD", @run.claim!("coinbase")
    assert_equal "SOL/USD", @run.claim!("kraken")
    assert_equal 42, @run.reload.markets.find { |row| row["symbol"] == "BTC-USD" }["trades"]
  end

  test "a stopped market retains its partial counts and the run reports failure" do
    @run.claim!("coinbase")
    result = Backfill::Result.new("coinbase", "BTC-USD")
    result.fetched = 1000
    result.error = "Timeout"
    @run.record!(result, finished: true)
    @run.finish!
    assert_equal "stopped", @run.reload.state
    assert_equal "stopped", @run.markets.first["state"]
    assert_equal 1000, @run.markets.first["trades"]
    assert_raises(ActiveRecord::RecordNotFound) { @run.prioritize!(pair: "DOGE-USD") }
  end

  test "GraphQL exposes the latest progress in one read" do
    result = Graph::Schema.execute("{ backfill { id state markets from to updatedAt } }")
    assert_nil result["errors"]
    assert_equal @run.id.to_s, result["data"]["backfill"]["id"]
    assert_equal 5, result["data"]["backfill"]["markets"].size
  end
end
