# The open lots of one asset (on one exchange, when pooled by venue), closed in the order `next_lot` picks.
class CostBasis::Pool
  attr_reader :lots

  def initialize(next_lot)
    @next_lot = next_lot
    @lots = []
  end

  def add(lot) = @lots << lot

  # Takes `quantity` coins out of the lots, the next lot first each time: the pieces taken, and how many
  # coins no lot covered.
  def take(quantity)
    pieces = []
    while quantity.positive? && (lot = @next_lot.call(@lots))
      piece, rest = lot.split(quantity)
      pieces << piece
      replace(lot, rest)
      quantity -= piece.quantity
    end
    [ pieces, quantity ]
  end

  private

  def replace(lot, rest)
    index = @lots.index { |open| open.equal?(lot) }
    rest ? @lots[index] = rest : @lots.delete_at(index)
  end
end
