module Graph
  module Types
    class VenueSignalsType < BaseObject
      description "One exchange's part of a pair's signals over the window. Ours, from its trades."

      field :exchange, String, "coinbase, kraken, cryptocom or gate.", null: false
      field :trades, Integer, "Trades in the window.", null: false
      field :volume, Float, "Size traded, in the base currency.", null: false
      field :vwap, Float, "Volume-weighted average price, in the quote currency."
      field :premium_bps, Float, "Its VWAP against the pair's across exchanges, in basis points."
      field :imbalance, Float, "(buy − sell) / (buy + sell) volume, from −1 to 1."
      field :volatility_bps, Float, "Realized volatility of its one-second VWAPs over the window, in basis points."
    end
  end
end
