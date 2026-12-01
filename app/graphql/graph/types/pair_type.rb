module Graph
  module Types
    class PairType < BaseObject
      description "One pair across every exchange we watch it on: the market view's aggregated quote and book."

      field :base, String, null: false
      field :quote, String, null: false
      field :best_bid, BestType, "The best bid across exchanges."
      field :best_ask, BestType, "The best ask across exchanges."
      field :markets, [ MarketType ], "Each exchange's market, with its ticker.", null: false
      field :bids, [ LevelType ], "The aggregated book's bids, best first." do
        argument :levels, Integer, required: false, default_value: 20
      end
      field :asks, [ LevelType ], "The aggregated book's asks, best first." do
        argument :levels, Integer, required: false, default_value: 20
      end

      def markets = object.tickers.map(&:market).presence || object.markets.with_ticker.order(:exchange).to_a
      def bids(levels:) = object.book(levels: levels.clamp(1, 100))[:bids]
      def asks(levels:) = object.book(levels: levels.clamp(1, 100))[:asks]
    end
  end
end
