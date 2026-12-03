module Graph
  module Types
    class RouteType < BaseObject
      description "Buy a dollar size of a coin on one exchange, walking its asks, and sell the same coins on " \
                  "another, walking its bids. Ours; nothing is traded."

      field :buy, String, "The exchange bought on.", null: false
      field :sell, String, "The exchange sold on.", null: false
      field :size, Integer, "Dollars bought.", null: false
      field :gross_bps, Float, "(what the sale brings − what the buy cost) / what the buy cost, in basis points, " \
                               "before fees.", null: false
      field :net_bps, Float, "The gross edge less both legs' taker fees; null when either fee is not set."
    end
  end
end
