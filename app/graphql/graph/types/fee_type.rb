module Graph
  module Types
    class FeeType < BaseObject
      description "An exchange's taker fee, as the person set it in config/fees.yml."

      field :exchange, String, "coinbase, kraken, cryptocom or gate.", null: false
      field :bps, Float, "The fee in basis points (0.2% is 20); null when not set, and then no net edge is given."
    end
  end
end
