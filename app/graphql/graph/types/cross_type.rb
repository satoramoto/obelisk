module Graph
  module Types
    class CrossType < BaseObject
      description "A pair's best bid and best ask across exchanges in one second, from each exchange's ticker. Ours."

      field :time, GraphQL::Types::ISO8601DateTime, "The second sampled.", null: false
      field :best_bid, Float, "The highest bid across exchanges, in the quote currency.", null: false
      field :bid_exchange, String, "Whose bid it is.", null: false
      field :best_ask, Float, "The lowest ask across exchanges.", null: false
      field :ask_exchange, String, "Whose ask it is.", null: false
      field :edge_bps, Float, "(best bid − best ask) / best ask, in basis points, before fees; positive when crossed.",
            null: false
      field :crossed, Boolean, "Whether the best bid is above the best ask.", null: false
      field :venues, Integer, "Exchanges quoted in that second.", null: false

      def time = object.bucket
      def crossed = object.crossed?
    end
  end
end
