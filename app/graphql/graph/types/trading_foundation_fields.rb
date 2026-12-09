module Graph
  module Types
    # Query fields for prediction markets, lifetime market histories, and event-driven backtests.
    module TradingFoundationFields
      extend ActiveSupport::Concern

      included do
        field :prediction_contracts, [ PredictionContractType ],
              "Tracked Kalshi and Polymarket prediction contracts with event and resolution metadata.",
              null: false do
          argument :exchange, String, required: false
          argument :status, String, required: false
          argument :event_id, String, required: false
          argument :limit, Integer, required: false, default_value: 100
        end

        field :market_histories, [ MarketHistoryType ],
              "Lifetime trade history ingestion progress across all tracked markets.",
              null: false do
          argument :exchange, String, required: false
          argument :incomplete_only, GraphQL::Types::Boolean, required: false, default_value: false
        end

        field :backtest_runs, [ BacktestRunType ],
              "Completed and recent event-driven backtest runs, newest first.",
              null: false do
          argument :strategy, String, required: false
          argument :limit, Integer, required: false, default_value: 50
        end

        field :backtest_run, BacktestRunType,
              "One event-driven backtest run with its simulated trades and equity curve." do
          argument :id, GraphQL::Types::ID, required: true
        end
      end

      def prediction_contracts(exchange: nil, status: nil, event_id: nil, limit: 100)
        scope = PredictionContract.includes(:market).ordered
        scope = scope.on(exchange) if exchange
        scope = scope.where(status: status) if status
        scope = scope.for_event(event_id) if event_id
        scope.limit(limit.clamp(1, QueryType::MAX)).to_a
      end

      def market_histories(exchange: nil, incomplete_only: false)
        scope = TradeHistory.ordered
        scope = scope.incomplete if incomplete_only
        scope = scope.joins(:market).where(markets: { exchange: exchange }) if exchange
        scope.to_a
      end

      def backtest_runs(strategy: nil, limit: 50)
        scope = BacktestRun.recent
        scope = scope.for_strategy(strategy) if strategy
        scope.limit(limit.clamp(1, QueryType::MAX)).to_a
      end

      def backtest_run(id:)
        BacktestRun.includes(:backtest_trades, :backtest_equity_points).find_by(id: id)
      end
    end
  end
end
