module Graph
  module Types
    class QueryType < BaseObject
      include TradingFoundationFields

      description "Everything Obelisk has saved about the markets it watches."

      field :markets, [ MarketType ], "Every market we watch, with its ticker, by pair then exchange.", null: false do
        argument :exchange, String, required: false
      end
      field :pair, PairType, "One pair across exchanges." do
        argument :base, String
        argument :quote, String
      end
      field :arbitrage, ArbitrageType, "One coin across the exchanges' dollar markets: its books, routes, gaps, " \
                                       "lean and leads.", null: false do
        argument :base, String, "The coin, such as PEARL."
      end
      field :candles, [ CandleType ], "A market's price history, oldest first.", null: false do
        argument :exchange, String
        argument :symbol, String
        argument :from, GraphQL::Types::ISO8601DateTime
        argument :to, GraphQL::Types::ISO8601DateTime, required: false
        argument :limit, Integer, required: false, default_value: 500
      end
      field :feeds, [ FeedType ], "Each exchange's feed.", null: false
      field :watchlist, [ PairType ], "The pairs the feeds watch, in the order they were added.", null: false
      field :catalog, [ CatalogPairType ], "The pairs the exchanges list, searched; watched first, at most " \
                                           "#{PairCatalog::LIMIT}.", null: false do
        argument :query, String, required: false, default_value: ""
        argument :quote, String, "A quote currency, or All.", required: false, default_value: "All"
      end
      field :relative_movement, [ RelativeMovementType ],
            "Watched coins versus a benchmark using closed minute candles on one exchange. Ours.", null: false do
        argument :exchange, String, required: false, default_value: "coinbase"
        argument :benchmark, String, required: false, default_value: "BTC-USD"
        argument :hours, Integer, "Window in hours, from 1 to 168.", required: false, default_value: 24
      end
      field :pair_movement, PairMovementType, "All watched pairs on one venue and quote, at a closed resolution.",
            null: false do
        argument :exchange, String, required: false, default_value: "coinbase"
        argument :quote, String, required: false, default_value: "USD"
        argument :interval, String, "Candle size: 1m, 5m, 15m, 1H, 4H or 1D.", required: false, default_value: "5m"
        argument :hours, Integer, "Window in hours, 1–720; aligned to UTC candle boundaries.",
                 required: false, default_value: 168
        argument :threshold_bps, Float, "Symmetric tracking band in log-return basis points, 0–1000.",
                 required: false, default_value: 10
      end
      field :trade_history, TradeHistoryType, "Your private buys and sells, with exact quantities and source amounts.",
            null: false do
        argument :venue, String, required: false
        argument :side, String, required: false
        argument :query, String, required: false
        argument :page, Integer, required: false, default_value: 1
        argument :limit, Integer, required: false, default_value: 50
      end

      field :cost_basis, CostBasisType, "Satoshi's lots and gains from their own fills, under one strategy.",
            null: false do
        argument :strategy, StrategyType, required: false, default_value: "fifo"
        argument :pooling, PoolingType, required: false, default_value: "universal"
      end

      def markets(exchange: nil)
        scope = Market.with_ticker.ordered
        (exchange ? scope.on(exchange) : scope).limit(MAX).to_a
      end

      def pair(base:, quote:) = Pair.new(base, quote)
      def arbitrage(base:) = Arbitrage::Ladder.new(base)

      def candles(exchange:, symbol:, from:, to: nil, limit: 500)
        Candle.minutes.of(Market.on(exchange).where(symbol: symbol)).between(from, to || Time.current)
              .chronological.limit(limit.clamp(1, MAX)).to_a
      end

      field :backfill, BackfillRunType, "Latest backfill progress, counted in markets, trades and minutes."

      def backfill = BackfillRun.latest

      def feeds = Feed.ordered.to_a
      def watchlist = Pair.watched
      def catalog(query:, quote:) = PairCatalog.new(query: query, quote: quote).rows

      def relative_movement(**options)
        RelativeMovement.new(**options).rows
      rescue ArgumentError => e
        raise GraphQL::ExecutionError, e.message
      end

      def pair_movement(**options)
        PairMovement.new(options)
      rescue ArgumentError => e
        raise GraphQL::ExecutionError, e.message
      end

      def trade_history(**options) = AccountHistory.new(**options)

      def cost_basis(strategy:, pooling:) = CostBasis.new(Fill.chronological, strategy: strategy, pooling: pooling)
    end
  end
end
