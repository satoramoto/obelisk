module Graph
  module Types
    class GapType < BaseObject
      description "A time one exchange's bid for a coin stood above another's ask for $1k or more, walked " \
                  "through both books (Dislocation). Ours."

      field :buy, String, "The exchange to buy on: the one whose ask was lower.", null: false
      field :sell, String, "The exchange to sell on: the one whose bid was higher.", null: false
      field :opened_at, GraphQL::Types::ISO8601DateTime, "When it opened.", null: false
      field :closed_at, GraphQL::Types::ISO8601DateTime, "When it closed; null while it is open."
      field :peak_bps, Float, "Its widest gross edge, in basis points, before fees.", null: false
      field :net_bps, Float, "That edge less both legs' taker fees; null when either fee is not set."
      field :seconds, Float, "How long it lasted, or has lasted so far.", null: false
      field :peak_size, Integer, "The most dollars crossed when it was widest.", null: false

      delegate :opened_at, :closed_at, :peak_bps, :peak_size, to: :gap

      def gap = object[:gap]
      def buy = gap.buy_exchange
      def sell = gap.sell_exchange
      def net_bps = gap.peak_net_bps(object[:fees])
      def seconds = gap.seconds(object[:at])
    end
  end
end
