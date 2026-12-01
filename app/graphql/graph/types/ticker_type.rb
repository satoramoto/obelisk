module Graph
  module Types
    class TickerType < BaseObject
      description "A market's latest top of book and last trade, as its exchange's ticker last said them."

      field :bid, Float, "The best bid, in the quote currency."
      field :bid_size, Float, "Size at the best bid, in the base currency."
      field :ask, Float, "The best ask, in the quote currency."
      field :ask_size, Float, "Size at the best ask, in the base currency."
      field :last, Float, "The last trade's price, in the quote currency."
      field :volume_24h, Float, "Traded in the last 24 hours, in the base currency, as the exchange counts it."
      field :change_24h, Float, "The price's change over the last 24 hours, in percent, as the exchange counts it."
      field :mid, Float,
            "Halfway between the best bid and ask, in the quote currency; the last price when a side is missing."
      field :spread_bps, Float, "The ask less the bid, in basis points of the mid."
      field :observed_at, GraphQL::Types::ISO8601DateTime,
            "When the exchange said it (when we read it, if it did not say).", null: false
    end
  end
end
