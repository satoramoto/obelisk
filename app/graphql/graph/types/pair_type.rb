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

      field :trades, [ TradeType ], "Its recent trades across exchanges, newest first.", null: false do
        argument :limit, Integer, required: false, default_value: 50
      end

      field :bars, [ BarType ], "Each exchange's bars of one size (1s, 1m or 1h), oldest first. PostgreSQL only: " \
                                "empty on SQLite.", null: false do
        argument :size, String, "1s, 1m or 1h.", required: false, default_value: "1m"
        argument :from, GraphQL::Types::ISO8601DateTime
        argument :to, GraphQL::Types::ISO8601DateTime, required: false
        argument :limit, Integer, required: false, default_value: 500
      end
      field :spreads, [ SpreadType ], "The cross-exchange spread minute by minute, oldest first. PostgreSQL only: " \
                                      "empty on SQLite.", null: false do
        argument :from, GraphQL::Types::ISO8601DateTime
        argument :to, GraphQL::Types::ISO8601DateTime, required: false
        argument :limit, Integer, required: false, default_value: 500
      end
      field :signals, SignalsType, "Price, flow, volatility and spread over the last `window` seconds (1 to 3600). " \
                                   "PostgreSQL only: null on SQLite." do
        argument :window, Integer, required: false, default_value: 60
      end

      def markets = object.tickers.map(&:market).presence || object.markets.with_ticker.order(:exchange).to_a
      def bids(levels:) = object.book(levels: levels.clamp(1, 100))[:bids]
      def asks(levels:) = object.book(levels: levels.clamp(1, 100))[:asks]
      def trades(limit:) = Trade.recent(object.markets, limit.clamp(1, MAX)).to_a

      def bars(from:, size: "1m", to: nil, limit: 500)
        return [] unless Timescale.enabled?

        TradeBar.sized(size).of(object.markets).between(from, to || Time.current).chronological.includes(:market)
                .limit(limit.clamp(1, MAX)).to_a
      rescue KeyError
        raise GraphQL::ExecutionError, "size must be one of #{TradeBar::SIZES.keys.join(", ")}"
      end

      def spreads(from:, to: nil, limit: 500)
        return [] unless Timescale.enabled?

        PairSpread.of(object).between(from, to || Time.current).chronological.limit(limit.clamp(1, MAX)).to_a
      end

      def signals(window:) = (Signals.new(object, window: window) if Timescale.enabled?)
    end
  end
end
