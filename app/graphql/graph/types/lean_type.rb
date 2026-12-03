module Graph
  module Types
    class LeanType < BaseObject
      description "Which way one exchange's book leans near its top. Ours."

      field :exchange, String, "coinbase, kraken, cryptocom or gate.", null: false
      field :quote, String, "The market's quote currency.", null: false
      field :imbalance, Float, "(dollars bid − dollars offered) / both, within the band: +1 all bids, −1 all asks; " \
                               "null when the band is empty."
      field :microprice_bps, Float, "How far the size-weighted top of book sits from the mid, in basis points; " \
                                    "positive leans up."
      field :spread_bps, Float, "(ask − bid) / mid, in basis points.", null: false
    end
  end
end
