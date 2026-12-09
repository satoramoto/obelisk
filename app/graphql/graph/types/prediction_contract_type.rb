module Graph
  module Types
    class PredictionContractType < BaseObject
      description "A prediction market contract on Kalshi or Polymarket, its question, outcome and settlement state."

      field :exchange, String, "Prediction venue: kalshi or polymarket.", null: false
      field :symbol, String, "The exchange's contract ticker or CLOB token id.", null: false
      field :event_id, String, "Identifier grouping contracts for the same underlying event.", null: false
      field :question, String, "Human-readable market question or title.", null: false
      field :outcome, String, "Contract outcome label, such as Yes or No.", null: false
      field :counterpart_symbol, String, "Complementary outcome symbol on the same event, when binary."
      field :close_at, GraphQL::Types::ISO8601DateTime, "When trading on this contract closes, in UTC."
      field :resolved_at, GraphQL::Types::ISO8601DateTime, "When the contract settled or resolved, in UTC."
      field :status, String, "Lifecycle state: open, closed or settled.", null: false
      field :settlement_price, DecimalType, "Final payout per contract in quote units (0 to 1), when settled."
      field :market, MarketType, "Linked Market row when this contract is watched."
    end
  end
end
