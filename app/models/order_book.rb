# One market's order book, kept in the feeds process's memory and changed by BookChanges. `depth`
# trims each side after a change, for exchanges that keep only the depth subscribed to (Kraken) and
# do not say when a level falls below it. Prices are the keys; a size of 0 removes the level.
class OrderBook
  attr_reader :at

  def initialize(depth: nil)
    @depth = depth
    @bids = {}
    @asks = {}
    @at = nil
  end

  def apply(change)
    if change.snapshot?
      @bids.clear
      @asks.clear
    end
    set(@bids, change.bids)
    set(@asks, change.asks)
    trim if @depth
    @at = change.at
    self
  end

  # The best `count` levels a side, best first, as [price, size].
  def bids(count = nil) = best(@bids, count, descending: true)
  def asks(count = nil) = best(@asks, count, descending: false)

  def best_bid = bids(1).first
  def best_ask = asks(1).first
  def empty? = @bids.empty? && @asks.empty?

  private

  def set(side, levels)
    levels.each { |price, size| size.zero? ? side.delete(price) : side[price] = size }
  end

  def trim
    [ [ @bids, true ], [ @asks, false ] ].each do |side, descending|
      next if side.size <= @depth

      keep = best(side, @depth, descending: descending).to_h
      side.select! { |price, _| keep.key?(price) }
    end
  end

  def best(side, count, descending:)
    prices = side.keys.sort
    prices.reverse! if descending
    prices = prices.first(count) if count
    prices.map { |price| [ price, side[price] ] }
  end
end
