require "test_helper"

class PairMovementTest < ActiveSupport::TestCase
  setup do
    @now = Time.utc(2026, 12, 6, 12)
    watch([ Exchange::Coinbase.new(%w[BTC-USD ETH-USD SOL-USD]) ])
    @markets = Market.on("coinbase").index_by(&:symbol)
  end

  test "relative log returns are the ratio change and reverse exactly across the matrix" do
    closes("BTC-USD", [ 100, 105 ])
    closes("ETH-USD", [ 100, 110 ])
    analysis = panel
    value = analysis.matrix.find { |row| row[:symbol] == "ETH-USD" }[:cells].first[:return_bps]

    assert_in_delta Math.log(1.1 / 1.05) * 10_000, value, 1e-9
    assert_in_delta(-value, analysis.matrix.first[:cells][1][:return_bps], 1e-9)
    assert_equal 0, analysis.matrix.first[:cells].first[:return_bps]
    assert_nil analysis.matrix.last[:cells].first[:return_bps]
  end

  test "every supported resolution reads exact closed UTC boundaries and ignores the open candle" do
    PairMovement::INTERVALS.each do |label, seconds|
      at = Bar.opening(@now, seconds)
      %w[BTC-USD ETH-USD].each do |symbol|
        3.times { |i| candle(symbol, at - (2 - i) * seconds, 100 + i * (symbol == "BTC-USD" ? 1 : 2)) }
        candle(symbol, at + 60, 999)
      end
      chain = panel(interval: label, hours: 48).chain(asset: "ETH-USD", benchmark: "BTC-USD")

      assert_equal at, chain.latest_at, label
      assert_in_delta (Math.log(104.0 / 102) - Math.log(102.0 / 101)) * 10_000,
                      chain.latest_return_bps, 1e-9, label
      Candle.delete_all
    end
  end

  test "a missing or nonpositive boundary breaks returns and transitions" do
    closes("BTC-USD", [ 100, 101, 102, 103, 104, 105 ])
    closes("ETH-USD", [ 100, 102, 0, 104, 105, 106 ])
    chain = panel.chain(asset: "ETH-USD", benchmark: "BTC-USD")

    assert_equal 3, chain.samples
    assert_equal 1, chain.transitions
    assert_in_delta 3.0 / 60, chain.coverage
    assert_nil chain.timeline[-3][:state]
  end

  test "an unavailable latest candle is null in the matrix and marked stale in the chain" do
    closes("BTC-USD", [ 100, 101, 102 ])
    closes("ETH-USD", [ 100, 103 ], last: @now - 60)
    analysis = panel
    chain = analysis.chain(asset: "ETH-USD", benchmark: "BTC-USD")

    assert_predicate chain, :stale
    assert_equal @now - 60, chain.latest_at
    assert_nil analysis.matrix[1][:cells][0][:return_bps]
  end

  test "reads are constant as the watchlist grows and selected chains share the return panel" do
    assert_queries_count(2) { exercise(panel) }
    watch([ Exchange::Coinbase.new((1..20).map { |i| "COIN#{i}-USD" }) ])

    assert_queries_count(2) { exercise(panel) }
  end

  test "different venues and quotes never enter a comparison" do
    watch([ Exchange::Kraken.new(%w[BTC/USD ETH/USD]), Exchange::Coinbase.new(%w[ETH-BTC]) ])

    assert_equal %w[BTC-USD ETH-USD SOL-USD], panel.symbols
    assert_raises(ArgumentError) { panel.chain(asset: "BTC-USD", benchmark: "ETH-BTC") }
    assert_raises(ArgumentError) { panel.chain(asset: "BTC-USD", benchmark: "BTC-USD") }
  end

  test "work is bounded by supported resolutions and a maximum thirty day window" do
    [ { interval: "1s" }, { hours: 0 }, { hours: 721 }, { threshold_bps: -1 },
      { threshold_bps: Float::INFINITY } ].each do |options|
      assert_raises(ArgumentError) { panel(**options) }
    end
  end

  private

  def panel(**options) = PairMovement.new({ interval: "1m", hours: 1 }.merge(options), now: @now)

  def closes(symbol, prices, last: @now)
    prices.each_with_index { |price, i| candle(symbol, last - (prices.size - i - 1) * 60, price) }
  end

  def candle(symbol, at, price)
    @markets.fetch(symbol).candles.create!(interval: 60, opened_at: at - 60,
                                           open: price, high: price, low: price, close: price)
  end

  def exercise(analysis)
    analysis.matrix
    analysis.chain(asset: "ETH-USD", benchmark: "BTC-USD").rows
    analysis.chain(asset: "SOL-USD", benchmark: "ETH-USD").timeline
  end
end
