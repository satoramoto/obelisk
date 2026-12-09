module Graph
  module Types
    class BacktestTradeType < BaseObject
      description "One simulated fill or binary settlement recorded during a backtest run."

      field :id, ID, "Unique identifier of the simulated trade.", null: false
      field :market_id, Integer, "Identifier of the market traded.", null: false
      field :side, String, "Trade side: buy, sell, or settle.", null: false
      field :price, DecimalType, "Simulated execution or settlement price, in quote currency.", null: false
      field :quantity, DecimalType, "Quantity traded or settled, in base units or contracts.", null: false
      field :fee, DecimalType, "Venue taker fee charged on the fill, in quote currency.", null: false
      field :slippage_bps, Float, "Adverse slippage applied to the fill, in basis points.", null: false
      field :realized_pnl, DecimalType, "Realized PnL on closing sells and settlements, in quote currency.", null: true
      field :executed_at, GraphQL::Types::ISO8601DateTime, "When the simulated trade executed, UTC.", null: false
    end
  end
end
