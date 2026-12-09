module Graph
  module Types
    class BacktestEquityPointType < BaseObject
      description "One mark-to-market equity snapshot recorded during a backtest run."

      field :at, GraphQL::Types::ISO8601DateTime, "Snapshot timestamp, UTC.", null: false
      field :cash, DecimalType, "Uninvested cash balance at this timestamp, in quote currency.", null: false
      field :positions_value, DecimalType, "Mark-to-market value of open positions, in quote currency.", null: false
      field :equity, DecimalType, "Total equity (cash plus positions value), in quote currency.", null: false
      field :drawdown_pct, Float, "Drawdown from peak equity up to this timestamp, in percent.", null: false
    end
  end
end
