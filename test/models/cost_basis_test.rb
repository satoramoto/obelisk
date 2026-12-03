require "test_helper"

# Every rule of CostBasis, on fills worked out by hand (docs/cost-basis.md, "A worked example").
class CostBasisTest < ActiveSupport::TestCase
  T0 = Time.utc(2026, 1, 5, 12)

  DEFAULTS = { venue: "coinbase", base: "BTC", quote: "USD", fee: "0", fee_asset: nil, message: {} }.freeze

  # A fill as an exchange would report it: `at:` says when, and venue, base, quote, fee and fee_asset may be named.
  def fill(side, quantity, price, **named)
    @fills = (@fills || 0) + 1
    row = DEFAULTS.merge(named.except(:at))
    Fill.new(fill_id: "f#{@fills}", symbol: "#{row[:base]}-#{row[:quote]}", side: side, quantity: quantity,
             price: price, executed_at: named.fetch(:at), **row)
  end

  # Three buys at 100 (with a 1 dollar fee), 300 and 200, then a sell of 1.5 at 400 with a 2 dollar fee.
  def three_buys_and_a_sell
    [ fill("buy", "1", "100", fee: "1", at: T0), fill("buy", "1", "300", at: T0 + 1.day),
      fill("buy", "1", "200", at: T0 + 2.days), fill("sell", "1.5", "400", fee: "2", at: T0 + 3.days) ]
  end

  def basis(strategy, fills = three_buys_and_a_sell, pooling: "universal")
    CostBasis.new(fills, strategy: strategy, pooling: pooling)
  end

  def d(text) = BigDecimal(text)

  test "FIFO sells the oldest lots first" do
    fifo = basis("fifo")

    assert_equal [ d("101"), d("150") ], fifo.disposals.map(&:cost)
    assert_equal d("347"), fifo.realized
    assert_equal [ d("0.5"), d("1") ], fifo.open_lots.map(&:quantity)
    assert_equal d("350"), fifo.open_cost
  end

  test "LIFO sells the newest lots first" do
    lifo = basis("lifo")

    assert_equal [ d("200"), d("150") ], lifo.disposals.map(&:cost)
    assert_equal d("248"), lifo.realized
    assert_equal d("251"), lifo.open_cost
  end

  test "HIFO sells the dearest lots first" do
    hifo = basis("hifo")

    assert_equal [ d("300"), d("100") ], hifo.disposals.map(&:cost)
    assert_equal d("198"), hifo.realized
    assert_equal d("201"), hifo.open_cost
  end

  test "a sell's proceeds are split over its lots by quantity and add up to the whole exactly" do
    pieces = basis("fifo").disposals

    assert_equal [ d("398.666666666666666667"), d("199.333333333333333333") ], pieces.map(&:proceeds)
    assert_equal d("598"), pieces.sum(&:proceeds)
  end

  test "whatever the strategy, the cost sold and the cost held add up to what was paid" do
    CostBasis::STRATEGIES.each_key do |strategy|
      result = basis(strategy)

      assert_equal d("601"), result.disposals.sum(&:cost) + result.open_cost, strategy
    end
  end

  test "a lot split three ways keeps its cost exactly" do
    fills = [ fill("buy", "3", "10", fee: "0.01", at: T0) ] + (1..3).map { |n| fill("sell", "1", "11", at: T0 + n) }
    costs = basis("fifo", fills).disposals.map(&:cost)

    assert_equal d("30.01"), costs.sum
    assert_equal d("10.003333333333333333"), costs.first
  end

  test "held more than a year is long term; sold on the anniversary is still short" do
    fills = [ fill("buy", "2", "100", at: Time.utc(2025, 1, 10, 15)),
              fill("sell", "1", "150", at: Time.utc(2026, 1, 10, 23)),
              fill("sell", "1", "160", at: Time.utc(2026, 1, 11, 1)) ]
    result = basis("fifo", fills)

    assert_equal %w[short long], result.disposals.map(&:term)
    assert_equal d("50"), result.realized("short")
    assert_equal d("60"), result.realized("long")
  end

  test "coins sold that no lot covers are a disposal with no cost, and no gain is counted for them" do
    result = basis("fifo", [ fill("buy", "1", "100", at: T0), fill("sell", "3", "200", at: T0 + 1) ])
    covered, short = result.disposals

    assert_equal [ d("1"), d("2") ], [ covered.quantity, short.quantity ]
    assert_nil short.cost
    assert_nil short.term
    assert_equal d("100"), result.realized
  end

  test "pooled by venue, a sell on one exchange cannot close a lot bought on another" do
    fills = [ fill("buy", "1", "100", at: T0), fill("sell", "1", "150", venue: "kraken", at: T0 + 1) ]

    assert_predicate basis("fifo", fills).disposals.first, :covered?
    assert_equal "coinbase", basis("fifo", fills).disposals.first.acquired_venue
    assert_not basis("fifo", fills, pooling: "venue").disposals.first.covered?
  end

  test "a fee taken in the base comes off what a buy brought in" do
    lot = basis("fifo", [ fill("buy", "1", "100", fee: "0.001", fee_asset: "BTC", venue: "cryptocom", at: T0) ])
          .open_lots.first

    assert_equal [ d("0.999"), d("100") ], [ lot.quantity, lot.cost ]
  end

  test "a fee in a third asset is left out and said so" do
    result = basis("fifo", [ fill("buy", "1", "100", fee: "2", fee_asset: "CRO", venue: "cryptocom", at: T0) ])

    assert_equal d("100"), result.open_cost
    assert_match "fee of 2.0 CRO is not counted", result.warnings.first.text
  end

  test "a fill quoted in a coin is left out until Obelisk has that coin's dollar price, and said so" do
    result = basis("fifo", [ fill("buy", "1", "0.05", base: "ETH", quote: "BTC", at: T0) ])

    assert_empty result.open_lots
    assert_match "quoted in BTC", result.warnings.first.text
  end

  test "a strategy or pooling it does not know is refused" do
    assert_raises(ArgumentError) { basis("average") }
    assert_raises(ArgumentError) { basis("fifo", pooling: "wallet") }
  end
end
