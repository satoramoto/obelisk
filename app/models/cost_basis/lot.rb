class CostBasis
  # Coins bought in one fill and not yet sold: how many, and what they cost in dollars, fee included.
  # `seq` is the fill's place in time, which breaks ties between lots bought at the same moment.
  Lot = Data.define(:asset, :venue, :fill_id, :acquired_at, :quantity, :cost, :seq) do
    def unit_cost = cost.div(quantity, SCALE + 20)

    # Up to `wanted` coins of this lot: the piece taken and the lot left behind (nil when nothing is),
    # the cost split in proportion so the two add up to the whole.
    def split(wanted)
      return [ self, nil ] if wanted >= quantity

      taken = (cost * wanted).div(quantity, SCALE + 20).round(SCALE)
      [ with(quantity: wanted, cost: taken), with(quantity: quantity - wanted, cost: cost - taken) ]
    end
  end
end
