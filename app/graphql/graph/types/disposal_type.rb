module Graph
  module Types
    class DisposalType < BaseObject
      description "Coins one sell took out of one lot. Worked out by Obelisk from the fills."

      field :asset, String, "The coin (BTC).", null: false
      field :venue, String, "The exchange it was sold on.", null: false
      field :fill_id, String, "The exchange's id for the sell.", null: false
      field :disposed_at, GraphQL::Types::ISO8601DateTime, "When it was sold.", null: false
      field :quantity, DecimalType, "Coins sold, in the coin.", null: false
      field :proceeds, DecimalType, "This part's share of what the sell brought in, fee off, in dollars.", null: false
      field :cost, DecimalType, "What the coins cost, in dollars; null when no lot covered them.", null: true
      field :gain, DecimalType, "Proceeds less cost, in dollars; null when no lot covered them.", null: true
      field :term, String, "short or long (held more than a year); null when no lot covered them.", null: true
      field :acquired_at, GraphQL::Types::ISO8601DateTime, "When the lot was bought.", null: true
      field :acquired_venue, String, "The exchange the lot was bought on.", null: true
    end
  end
end
