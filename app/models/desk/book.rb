# The Order Book widget's levels for one pair: every exchange's book merged, or one exchange's, and
# each exchange's share of the size shown (ours, rounded to whole percent).
class Desk::Book
  LEVELS = 9
  VENUES = Parts::VenueTag::CODES.invert

  def initialize(pair, source)
    @pair = pair
    @source = source
  end

  # Asks from the far level in to the spread, bids from the spread out, as [price, size].
  def asks = levels[:asks].reverse.map { |level| [ level.price, level.size ] }
  def bids = levels[:bids].map { |level| [ level.price, level.size ] }

  # { CB: 42, KR: 31, CDC: 27 }: each venue's part of the size on both sides.
  def mix
    total = sizes.values.sum
    return {} unless total.positive?

    VENUES.to_h { |code, exchange| [ code.to_sym, (sizes[exchange] / total * 100).round ] }
  end

  private

  def levels
    @levels ||= @pair.book(levels: LEVELS, exchanges: @source == "Aggregated" ? nil : [ VENUES.fetch(@source) ])
  end

  # { exchange => size } across the levels shown.
  def sizes
    @sizes ||= (levels[:asks] + levels[:bids]).each_with_object(Hash.new(0.0)) do |level, by_venue|
      level.venues.each { |exchange, size| by_venue[exchange] += size }
    end
  end
end
