module Graph
  module Types
    class LotType < BaseObject
      description "Coins bought in one fill and still held. Worked out by Obelisk from the fills."

      field :asset, String, "The coin (BTC).", null: false
      field :venue, String, "The exchange it was bought on: coinbase, kraken, cryptocom or gate.", null: false
      field :fill_id, String, "The exchange's id for the fill that bought it.", null: false
      field :acquired_at, GraphQL::Types::ISO8601DateTime, "When it was bought.", null: false
      field :quantity, DecimalType, "Coins still held, in the coin.", null: false
      field :cost, DecimalType, "What those coins cost, fee included, in dollars.", null: false
      field :unit_cost, DecimalType, "Cost per coin, in dollars.", null: false
    end
  end
end
