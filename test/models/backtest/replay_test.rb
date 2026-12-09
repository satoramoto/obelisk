require "test_helper"

class Backtest::ReplayTest < ActiveSupport::TestCase
  setup do
    @t0 = Time.utc(2026, 12, 1, 12, 0, 0)
    @market = Market.create!(exchange: "coinbase", symbol: "BTC-USD", base: "BTC", quote: "USD")
    @other = Market.create!(exchange: "coinbase", symbol: "ETH-USD", base: "ETH", quote: "USD")
  end

  test "orders simultaneous events as quote before trade before resolution" do
    at = @t0 + 30
    Trade.create!(market: @market, trade_id: "t2", side: "buy", price: 100.5, size: 1.0, traded_at: at)
    Trade.create!(market: @market, trade_id: "t1", side: "sell", price: 100.0, size: 0.5, traded_at: at)
    Quote.create!(market: @market, sampled_at: at, observed_at: at, bid: 99.9, ask: 100.1)
    insert_contract(@market.id, at, "1")

    events = Backtest::Replay.new(market_ids: [ @market.id ], from_at: @t0, to_at: @t0 + 60).to_a

    assert_equal %i[quote trade trade resolution], events.map(&:kind)
    assert_equal %w[t2 t1], events.select { |e| e.kind == :trade }.map(&:trade_id)
    assert_equal BigDecimal("1"), events.last.settlement_price
  end

  test "streams identically across bounded time chunks and excludes other markets" do
    5.times do |i|
      at = @t0 + (i * 30)
      Quote.create!(market: @market, sampled_at: at, observed_at: at, bid: 100 + i, ask: 101 + i)
      Trade.create!(market: @market, trade_id: "m-#{i}", side: "buy", price: 100.5 + i, size: 1.0, traded_at: at + 5)
      Trade.create!(market: @other, trade_id: "o-#{i}", side: "buy", price: 50 + i, size: 1.0, traded_at: at)
    end

    single = Backtest::Replay.new(market_ids: [ @market.id ], from_at: @t0, to_at: @t0 + 200).to_a
    chunked = Backtest::Replay.new(
      market_ids: [ @market.id ], from_at: @t0, to_at: @t0 + 200, options: { chunk_seconds: 40 }
    ).to_a

    assert_equal 10, single.size
    assert_equal single, chunked
    assert(single.all? { |e| e.market_id == @market.id })
  end

  test "time_shift and block_shuffle keep timestamps in window and strictly chronological" do
    10.times do |i|
      at = @t0 + (i * 60)
      Trade.create!(market: @market, trade_id: "s-#{i}", side: "buy", price: 100 + i, size: 1.0, traded_at: at)
    end
    to_at = @t0 + 600

    shifted = Backtest::Replay.new(
      market_ids: [ @market.id ], from_at: @t0, to_at: to_at, options: { time_shift: 180 }
    ).to_a
    shuffled = Backtest::Replay.new(
      market_ids: [ @market.id ], from_at: @t0, to_at: to_at, options: { block_shuffle: 120, seed: 7 }
    ).to_a

    assert_equal 10, shifted.size
    assert_equal shifted.map(&:at).sort, shifted.map(&:at)
    assert(shifted.all? { |e| e.at >= @t0 && e.at <= to_at })

    assert_equal 10, shuffled.size
    assert_equal shuffled.map(&:at).sort, shuffled.map(&:at)
    assert_not_equal (100..109).map { |p| BigDecimal(p.to_s) }, shuffled.map(&:price)
  end

  private

  def insert_contract(market_id, resolved_at, settlement_price)
    now = Time.current
    stmt = "INSERT INTO prediction_contracts " \
           "(exchange, symbol, market_id, event_id, question, outcome, resolved_at, status, settlement_price, " \
           "metadata, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"
    sql = ActiveRecord::Base.sanitize_sql_array(
      [ stmt, "polymarket", "TEST-YES", market_id, "evt-1", "Will test pass?", "YES",
        resolved_at, "resolved", settlement_price, "{}", now, now ]
    )
    ActiveRecord::Base.connection.execute(sql)
  end
end
