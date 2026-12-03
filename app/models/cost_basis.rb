# What Satoshi's coins cost, worked out from their own fills (docs/cost-basis.md). Every buy opens a lot;
# every sell closes lots in the order a strategy picks, and each lot it closes, whole or in part, is a
# Disposal with its share of the proceeds and its gain. The same fills under FIFO, LIFO and HIFO side by
# side are three CostBasis, one for each strategy.
#
# Lots are pooled for the whole account (universal) or for each exchange (venue): the second is how US
# rules have counted crypto since 2025, wallet by wallet. Every figure here is ours, worked out from the
# exchanges' fills, never read from an exchange. Money is BigDecimal throughout.
class CostBasis
  # The lot a sell closes first.
  STRATEGIES = {
    "fifo" => ->(lots) { lots.min_by { |lot| [ lot.acquired_at, lot.seq ] } },
    "lifo" => ->(lots) { lots.max_by { |lot| [ lot.acquired_at, lot.seq ] } },
    "hifo" => ->(lots) { lots.max_by { |lot| [ lot.unit_cost, -lot.seq ] } }
  }.freeze
  POOLINGS = %w[universal venue].freeze
  # Quote currencies counted as dollars, one for one. A fill quoted in anything else (ETH-BTC) needs the
  # quote's dollar price at the time, which Obelisk does not keep yet, so it is left out and said so.
  CASH = %w[USD USDC USDT].freeze
  # Decimal places kept when a lot's cost or a sell's proceeds is split.
  SCALE = 18

  Warning = Data.define(:venue, :fill_id, :text)

  attr_reader :strategy, :pooling, :disposals, :warnings

  def initialize(fills, strategy: "fifo", pooling: "universal")
    @strategy = choose(strategy, STRATEGIES.keys)
    @pooling = choose(pooling, POOLINGS)
    @pools = Hash.new { |pools, key| pools[key] = Pool.new(STRATEGIES.fetch(strategy)) }
    @disposals = []
    @warnings = []
    replay(fills)
  end

  # The lots still held, oldest first.
  def open_lots = @pools.values.flat_map(&:lots).sort_by { |lot| [ lot.acquired_at, lot.seq ] }

  # The gain on every disposal a lot covered, in dollars: all of it, or the short or long term part.
  def realized(term = nil)
    covered = disposals.select(&:covered?)
    covered = covered.select { |disposal| disposal.term == term } if term
    covered.sum(BigDecimal(0), &:gain)
  end

  # What the open lots cost, in dollars.
  def open_cost = open_lots.sum(BigDecimal(0), &:cost)

  private

  # Every fill in the order it happened.
  def replay(fills)
    fills.sort_by { |fill| [ fill.executed_at, fill.id.to_i ] }.each_with_index { |fill, seq| apply(fill, seq) }
  end

  def apply(fill, seq)
    return warn(fill, "quoted in #{fill.quote}, which has no dollar price here yet") unless CASH.include?(fill.quote)

    warn(fill, "fee of #{fill.fee.to_s("F")} #{fill.fee_asset} is not counted") unless fill.fee_counted?
    fill.buy? ? acquire(fill, seq) : dispose(fill)
  end

  def acquire(fill, seq)
    pool(fill).add(Lot.new(asset: fill.base, venue: fill.venue, fill_id: fill.fill_id, acquired_at: fill.executed_at,
                           quantity: fill.base_moved, cost: fill.cost, seq: seq))
  end

  # Closes lots for a sell. What no lot covers (coins bought elsewhere, or moved in) is a Disposal with no cost.
  def dispose(fill)
    pieces, short = pool(fill).take(fill.base_moved)
    lots = short.positive? ? pieces + [ nil ] : pieces
    shares = split(fill.proceeds, pieces.map(&:quantity) + (short.positive? ? [ short ] : []))
    lots.zip(shares) { |lot, (quantity, proceeds)| @disposals << Disposal.of(fill, lot, quantity, proceeds) }
  end

  # `total` split over `quantities` in proportion, each share rounded to SCALE and the last taking what
  # rounding left, so the shares add up to the total exactly. Pairs each quantity with its share.
  def split(total, quantities)
    whole = quantities.sum
    shares = quantities[0...-1].map { |quantity| (total * quantity).div(whole, SCALE + 20).round(SCALE) }
    quantities.zip(shares << (total - shares.sum))
  end

  def choose(value, from) = from.include?(value) ? value : raise(ArgumentError, "#{value} is not one of #{from}")
  def pool(fill) = @pools[pooling == "venue" ? [ fill.base, fill.venue ] : [ fill.base ]]
  def warn(fill, text) = @warnings << Warning.new(venue: fill.venue, fill_id: fill.fill_id, text: text)
end
