class CostBasis
  # Coins one sell took out of one lot: what they brought in and what they cost, in dollars. With no lot
  # (coins Obelisk never saw bought), cost and acquired_at are nil and there is no gain to count.
  Disposal = Data.define(:asset, :venue, :fill_id, :disposed_at, :quantity, :proceeds, :cost, :acquired_at,
                         :acquired_venue) do
    def self.of(fill, lot, quantity, proceeds)
      new(asset: fill.base, venue: fill.venue, fill_id: fill.fill_id, disposed_at: fill.executed_at,
          quantity: quantity, proceeds: proceeds, cost: lot&.cost, acquired_at: lot&.acquired_at,
          acquired_venue: lot&.venue)
    end

    def covered? = !cost.nil?
    def gain = covered? ? proceeds - cost : nil

    # Long term when held more than a year: sold after the anniversary of the day it was bought.
    def term
      return unless covered?

      disposed_at.to_date > acquired_at.to_date.next_year ? "long" : "short"
    end
  end
end
