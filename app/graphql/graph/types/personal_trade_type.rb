module Graph
  module Types
    class PersonalTradeType < BaseObject
      description "One private fill or regular Coinbase app purchase, separate from public market trades."
      field :id, ID, "Stable source-prefixed local identifier.", null: false
      field :venue, String, "Exchange reporting this trade.", null: false
      field :source, String, "advanced_trade, coinbase_app or kraken.", null: false
      field :source_name, String, "Human-readable history source.", null: false
      field :side, String, "buy or sell.", null: false
      field :status, String, "Transaction status reported by the source; fills are completed.", null: false
      field :symbol, String, "Base and quote/native currencies, joined with a hyphen.", null: false
      field :base, String, "Currency of the traded quantity.", null: false
      field :quote, String, "Execution quote currency, or native currency for a Coinbase app transaction.", null: false
      field :quantity, DecimalType, "Positive magnitude of coins bought or sold, exact decimal text.", null: false
      field :price, DecimalType,
            "Execution price per base coin in quote currency; absent for regular Coinbase transactions."
      field :fee, DecimalType, "Fee amount as exact text; absent when the source does not report one."
      field :fee_currency, String, "Currency of the fee.", null: false
      field :value, DecimalType,
            "Fill quantity × price before fees, or Coinbase's reported native amount; positive magnitude."
      field :value_kind, String, "calculated for fills, reported for regular Coinbase transactions.", null: false
      field :executed_at, GraphQL::Types::ISO8601DateTime, "Execution or transaction creation time in UTC.", null: false
    end
  end
end
