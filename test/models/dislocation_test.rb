require "test_helper"

class DislocationTest < ActiveSupport::TestCase
  NOW = Time.utc(2026, 12, 3, 23, 30, 0)
  FEES = Arbitrage::Fees.new("coinbase" => 0, "kraken" => 0, "gate" => 20, "cryptocom" => nil)

  def market(exchange, symbol, base, quote)
    Market.create!(exchange: exchange, symbol: symbol, base: base, quote: quote)
  end

  def book(market, bids:, asks:, at: NOW)
    BookSnapshot.create!(market: market, bids: bids, asks: asks, observed_at: at)
  end

  def ladder(base = "PEARL", fees: FEES, now: NOW) = Arbitrage::Ladder.new(base, fees: fees, now: now)

  setup do
    @coinbase = market("coinbase", "PEARL-USD", "PEARL", "USD")
    @kraken = market("kraken", "PEARL/USD", "PEARL", "USD")
    @gate = market("gate", "PEARL_USDT", "PEARL", "USDT")
  end

  test "a dislocation opens when two books cross, widens while they stay crossed, and closes when they do not" do
    cheap = book(@coinbase, bids: [ [ 1.50, 10_000 ] ], asks: [ [ 1.51, 1_000 ], [ 1.60, 10_000 ] ])
    dear = book(@kraken, bids: [ [ 1.53, 10_000 ] ], asks: [ [ 1.54, 10_000 ] ])
    Dislocation.track!(bases: %w[PEARL], fees: FEES, now: NOW)
    opened = Dislocation.sole

    assert_equal %w[PEARL coinbase kraken], opened.key
    assert_equal 1_000, opened.peak_size, "$5,000 walks past 1.51 into 1.60"

    dear.update!(bids: [ [ 1.55, 10_000 ] ], observed_at: NOW + 1)
    cheap.update!(observed_at: NOW + 1)
    Dislocation.track!(bases: %w[PEARL], fees: FEES, now: NOW + 1)

    assert_in_delta Arbitrage.bps(1.51, 1.55), opened.reload.peak_bps
    assert_equal NOW + 1, opened.peak_at

    dear.update!(bids: [ [ 1.50, 10_000 ] ], observed_at: NOW + 3)
    cheap.update!(observed_at: NOW + 3)
    Dislocation.track!(bases: %w[PEARL], fees: FEES, now: NOW + 3)

    assert_equal NOW + 3, opened.reload.closed_at
    assert_in_delta 3.0, opened.seconds
    assert_equal 1, Dislocation.count
  end

  test "a dislocation closes when a feed stops and its book goes stale" do
    book(@coinbase, bids: [ [ 1.50, 10_000 ] ], asks: [ [ 1.51, 10_000 ] ])
    book(@kraken, bids: [ [ 1.53, 10_000 ] ], asks: [ [ 1.54, 10_000 ] ])
    Dislocation.track!(bases: %w[PEARL], fees: FEES, now: NOW)
    Dislocation.track!(bases: %w[PEARL], fees: FEES, now: NOW + 30)

    assert_not Dislocation.sole.open?
  end

  test "the net edge of a dislocation takes off the fees set now" do
    gap = Dislocation.new(buy_exchange: "gate", sell_exchange: "kraken", peak_bps: 50)

    assert_in_delta 30, gap.peak_net_bps(FEES)
    assert_nil gap.peak_net_bps(Arbitrage::Fees.new({}))
  end
end
