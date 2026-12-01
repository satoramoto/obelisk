module Graph
  module Types
    class QueryType < BaseObject
      description "Everything Obelisk has saved about the markets it watches."

      field :markets, [ MarketType ], "Every market we watch, with its ticker, by pair then exchange.", null: false do
        argument :exchange, String, required: false
      end
      field :pair, PairType, "One pair across exchanges." do
        argument :base, String
        argument :quote, String
      end
      field :candles, [ CandleType ], "A market's price history, oldest first.", null: false do
        argument :exchange, String
        argument :symbol, String
        argument :from, GraphQL::Types::ISO8601DateTime
        argument :to, GraphQL::Types::ISO8601DateTime, required: false
        argument :limit, Integer, required: false, default_value: 500
      end
      field :feeds, [ FeedType ], "Each exchange's feed.", null: false

      def markets(exchange: nil)
        scope = Market.with_ticker.ordered
        (exchange ? scope.on(exchange) : scope).limit(MAX).to_a
      end

      def pair(base:, quote:) = Pair.new(base, quote)

      def candles(exchange:, symbol:, from:, to: nil, limit: 500)
        Candle.minutes.of(Market.on(exchange).where(symbol: symbol)).between(from, to || Time.current)
              .chronological.limit(limit.clamp(1, MAX)).to_a
      end

      def feeds = Feed.ordered.to_a
    end
  end
end
