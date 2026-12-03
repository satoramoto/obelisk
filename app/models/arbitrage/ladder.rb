# One coin across the exchanges' dollar markets, now (Arbitrage::Venue): each venue's top of book and
# depth, and the best route at each size: buy SIZE dollars of the coin on one exchange, walking its
# asks, and sell the same coins on another, walking its bids. The gross edge is what the sale brings
# over what the buy cost, in basis points; the net edge takes off both legs' taker fees
# (Arbitrage::Fees). Two statements.
class Arbitrage::Ladder
  # The sizes a route is worked out at, in dollars.
  SIZES = [ 1_000, 5_000, 25_000, 100_000 ].freeze
  # The band a venue's depth is counted within, in basis points of its mid.
  DEPTH_BPS = 100

  Route = Data.define(:buy, :sell, :size, :gross_bps, :net_bps)

  attr_reader :base, :venues, :fees, :at

  def initialize(base, fees: Arbitrage::Fees.configured, now: Time.current)
    @base = base.upcase
    @fees = fees
    @at = now
    @venues = Arbitrage::Venue.of(@base, dollars: Arbitrage::Dollars.new(now: now), now: now)
  end

  # The best route at `size`: the widest gross edge of every pair of venues, crossed or not; nil when
  # fewer than two venues have a book deep enough.
  def route(size) = routes(size).max_by(&:gross_bps)

  # Every pair of venues at `size` whose books are deep enough for it.
  def routes(size)
    venues.permutation(2).filter_map do |buy, sell|
      next if buy.exchange == sell.exchange

      coins = buy.buys(size)
      proceeds = coins && sell.sells(coins)
      route_of(buy, sell, size, proceeds) if proceeds
    end
  end

  # The best route at each of SIZES; nil where none is deep enough.
  def by_size = SIZES.index_with { |size| route(size) }

  # The best bid and ask across venues: the venue each is on.
  def best_bid = venues.max_by(&:bid)
  def best_ask = venues.min_by(&:ask)

  private

  def route_of(buy, sell, size, proceeds)
    gross = Arbitrage.bps(size.to_f, proceeds)
    fee = fees.round_trip(buy.exchange, sell.exchange)
    Route.new(buy: buy.exchange, sell: sell.exchange, size: size, gross_bps: gross, net_bps: fee && (gross - fee))
  end
end
