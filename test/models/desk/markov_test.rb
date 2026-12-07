require "test_helper"

class Desk::MarkovTest < ActiveSupport::TestCase
  setup do
    Rails.cache.clear
    @now = Time.utc(2026, 12, 6, 12)
    watch([ Exchange::Coinbase.new(%w[BTC-USD ETH-USD SOL-USD]) ])
  end

  teardown { Rails.cache.clear }

  test "the Markov layout validates controls and selects distinct watched pairs" do
    desk = Desk.new({ layout: "Markov", "markov-interval" => "invalid", "markov-asset" => "BTC-USD" }, now: @now)
    props = desk.markov

    assert_predicate desk.state, :markov?
    assert_equal "5m", props[:interval]
    assert_equal "BTC-USD", props[:benchmark]
    assert_equal "ETH-USD", props[:asset]
    assert_equal 2016, props[:chain][:expected_samples]
  end

  test "choosing a matrix cell selects that ordered pair and keeps resolution and band" do
    props = Desk.new({ "markov-asset" => "SOL-USD", "markov-benchmark" => "ETH-USD",
                       "markov-interval" => "1H", "markov-band" => "25bp" }, now: @now).markov

    assert_equal "SOL-USD", props[:asset]
    assert_equal "ETH-USD", props[:benchmark]
    assert_equal "25bp", props[:band]
    assert_equal 168, props[:chain][:expected_samples]
  end

  test "the reading guide stays open across refreshes and control changes" do
    params = { layout: "Markov", "markov-guide" => "open", "markov-interval" => "1H" }
    assert Desk.new(params, now: @now).markov[:guide_open]
    assert Desk.new(params.merge("markov-interval" => "5m"), now: @now + 30).markov[:guide_open]
    assert_not Desk.new(params.except("markov-guide"), now: @now).markov[:guide_open]
  end

  test "switching venue cannot reuse the previous venue's chain" do
    watch([ Exchange::CryptoCom.new(%w[BTC_USD ETH_USD]) ])
    props = Desk.new({ "markov-venue" => "CDC" }, now: @now).markov

    assert_equal %w[BTC_USD ETH_USD], props[:symbols]
    assert_equal "BTC_USD", props[:benchmark]
  end

  test "the cached summary avoids rereading candles but expires after thirty seconds" do
    state = Desk::State.new({}, %w[BTC-USD ETH-USD])
    previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    ActiveRecord::Base.uncached do
      assert_queries_count(4) { Desk::Markov.new(state, now: @now).props }
      assert_queries_count(2) { Desk::Markov.new(state, now: @now + 10).props }
      assert_queries_count(4) { Desk::Markov.new(state, now: @now + 31).props }
    end
  ensure
    Rails.cache = previous_cache
  end

  test "the Desk ETag advances when the Markov cache expires even without feed writes" do
    [ { layout: "Markov" }, { expand: "markov" } ].each do |params|
      before = Desk.new(params, now: @now).version

      assert_equal before, Desk.new(params, now: @now + 10).version
      assert_not_equal before, Desk.new(params, now: @now + 30).version
    end
  end

  test "an empty watchlist produces an explicit empty state" do
    Watch.delete_all
    props = Desk.new({ layout: "Markov" }, now: @now).markov

    assert_empty props[:symbols]
    assert_nil props[:chain]
  end
end
