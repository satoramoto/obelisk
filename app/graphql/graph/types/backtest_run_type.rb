module Graph
  module Types
    class BacktestRunType < BaseObject
      description "One execution of a strategy over historical quotes, trades, and prediction resolutions."

      field :id, ID, "Unique identifier of the backtest run.", null: false
      field :strategy, String, "Registered strategy name.", null: false
      field :params, GraphQL::Types::JSON, "Strategy configuration parameters as JSON.", null: false
      field :market_ids, [ Integer ], "Market IDs replayed in this run.", null: false
      field :from_at, GraphQL::Types::ISO8601DateTime, "Start of the replay window, UTC.", null: false
      field :to_at, GraphQL::Types::ISO8601DateTime, "End of the replay window, UTC.", null: false
      field :split, String, "Dataset split: dev, validation, holdout, walk_forward, or placebo.", null: false
      field :status, String, "Run lifecycle status: pending, running, completed, or failed.", null: false
      field :initial_cash, DecimalType, "Starting cash balance, in quote currency.", null: false
      field :summary, BacktestSummaryType, "Computed performance metrics for the run.", null: false
      field :error, String, "Error message if the run failed.", null: true
      field :started_at, GraphQL::Types::ISO8601DateTime, "When execution began, UTC.", null: true
      field :finished_at, GraphQL::Types::ISO8601DateTime, "When execution finished, UTC.", null: true
      field :created_at, GraphQL::Types::ISO8601DateTime, "When the run record was created, UTC.", null: false
      field :trades, [ BacktestTradeType ], "Simulated trades in chronological order.", null: false
      field :equity_points, [ BacktestEquityPointType ], "Equity curve snapshots in chronological order.", null: false

      def trades = object.backtest_trades.chronological
      def equity_points = object.backtest_equity_points.chronological
    end
  end
end
