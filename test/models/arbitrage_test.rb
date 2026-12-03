require "test_helper"

class ArbitrageTest < ActiveSupport::TestCase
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

  test "walks the asks for what dollars buy and the bids for what coins bring" do
    book(@coinbase, bids: [ [ 1.50, 100 ], [ 1.49, 1000 ] ], asks: [ [ 1.51, 100 ], [ 1.52, 1000 ] ])
    venue = ladder.venues.sole

    assert_in_delta 100 + (49.0 / 1.52), venue.buys(200)
    assert_in_delta 150 + (1.49 * 50), venue.sells(150)
    assert_nil venue.buys(10_000), "deeper than the book saved"
    assert_in_delta 66.4, venue.spread_bps, 0.1
  end

  test "the best route buys where it is cheap and sells where it is dear, after each leg's fee" do
    book(@coinbase, bids: [ [ 1.50, 10_000 ] ], asks: [ [ 1.51, 10_000 ] ])
    book(@kraken, bids: [ [ 1.53, 10_000 ] ], asks: [ [ 1.54, 10_000 ] ])
    route = ladder.route(1_000)

    assert_equal %w[coinbase kraken], [ route.buy, route.sell ]
    assert_in_delta Arbitrage.bps(1.51, 1.53), route.gross_bps
    assert_in_delta route.gross_bps, route.net_bps, 1e-9, "both fees waived"
  end

  test "USDT is turned into USD at a watched USDT-USD market's mid, or taken at par and marked" do
    book(@gate, bids: [ [ 1.50, 10 ] ], asks: [ [ 1.51, 10 ] ])

    assert_predicate ladder.venues.sole, :par?
    tether = market("kraken", "USDT/USD", "USDT", "USD")
    Ticker.create!(market: tether, bid: 0.998, ask: 1.0, observed_at: NOW)
    venue = ladder.venues.sole

    assert_not venue.par?
    assert_in_delta 1.50 * 0.999, venue.bid
  end

  test "a venue whose fee is not known has no net edge, and Gate's fee comes off both legs" do
    book(@kraken, bids: [ [ 1.53, 10_000 ] ], asks: [ [ 1.54, 10_000 ] ])
    book(@gate, bids: [ [ 1.50, 10_000 ] ], asks: [ [ 1.51, 10_000 ] ])
    route = ladder.route(1_000)

    assert_equal %w[gate kraken], [ route.buy, route.sell ]
    assert_in_delta route.gross_bps - 20, route.net_bps
    assert_nil ladder(fees: Arbitrage::Fees.new("kraken" => 0)).route(1_000).net_bps
  end

  test "a book older than FRESH is left out" do
    book(@coinbase, bids: [ [ 1.50, 10 ] ], asks: [ [ 1.51, 10 ] ], at: NOW - 11.seconds)

    assert_empty ladder.venues
  end

  test "a book's lean: imbalance within the band, and the microprice from the mid" do
    book(@coinbase, bids: [ [ 1.50, 300 ], [ 1.40, 1_000 ] ], asks: [ [ 1.52, 100 ], [ 1.60, 1_000 ] ])
    row = Arbitrage::Lean.new(ladder.venues, band: "1%").rows.sole

    imbalance = ((1.50 * 300) - (1.52 * 100)) / ((1.50 * 300) + (1.52 * 100))

    assert_in_delta imbalance, row.imbalance
    micro = ((1.50 * 100) + (1.52 * 300)) / 400.0
    assert_in_delta Arbitrage.bps(1.51, micro), row.microprice_bps
    assert_predicate row.microprice_bps, :positive?, "heavier bids lean up"
  end

  test "lead-lag finds the exchange whose moves the other repeats a few seconds later" do
    moves = Array.new(200) { |i| Math.sin(i * 1.7) * 0.01 }
    levels = moves.each_with_object([ 1.5 ]) { |move, prices| prices << (prices.last * (1 + move)) }
    rows = levels.each_with_index.flat_map do |price, i|
      at = NOW - 200 + i
      follow = levels[[ i - 2, 0 ].max]
      [ { market_id: @coinbase.id, sampled_at: at, observed_at: at, bid: price, ask: price },
        { market_id: @kraken.id, sampled_at: at, observed_at: at, bid: follow, ask: follow } ]
    end
    Quote.insert_all(rows)
    lead = Arbitrage::LeadLag.new("PEARL", now: NOW).leads.sole

    assert_equal %w[coinbase kraken 2], [ lead.leader, lead.follower, lead.lag_seconds.to_s ]
    assert_operator lead.correlation, :>, 0.99
  end
end
