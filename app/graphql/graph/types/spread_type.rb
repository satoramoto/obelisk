module Graph
  module Types
    class SpreadType < BaseObject
      description "One minute of a pair's cross-exchange spread, from each exchange's ticker sampled each second. " \
                  "Crossed means one exchange's best bid was above another's best ask. Ours."

      field :time, GraphQL::Types::ISO8601DateTime, "When the minute opens.", null: false
      field :seconds, Integer, "Seconds in the minute with two or more exchanges quoted.", null: false
      field :crossed_seconds, Integer, "Of those, the seconds the exchanges were crossed.", null: false
      field :max_edge_bps, Float, "The largest (best bid − best ask) / best ask, in basis points, before fees.",
            null: false
      field :mean_edge_bps, Float, "Its mean over the seconds, in basis points; negative when not crossed.", null: false

      def time = object.bucket
    end
  end
end
