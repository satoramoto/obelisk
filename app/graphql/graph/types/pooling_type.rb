module Graph
  module Types
    class PoolingType < GraphQL::Schema::Enum
      description "Which lots a sell may close."

      value "UNIVERSAL", "Any lot of the coin, on any exchange.", value: "universal"
      value "VENUE", "Only lots bought on the exchange it sold on: wallet by wallet, as US rules count from 2025.",
            value: "venue"
    end
  end
end
