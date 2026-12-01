module Graph
  module Types
    class CandleType < BaseObject
      description "A market's price over one interval, built from its trades."

      field :opened_at, GraphQL::Types::ISO8601DateTime, "The start of the interval.", null: false
      field :interval, Integer, "Its length, in seconds.", null: false
      field :open, Float, "The first trade's price, in the quote currency.", null: false
      field :high, Float, "The highest trade price, in the quote currency.", null: false
      field :low, Float, "The lowest trade price, in the quote currency.", null: false
      field :close, Float, "The last trade's price, in the quote currency.", null: false
      field :volume, Float, "Traded in the interval, in the base currency.", null: false
      field :trades, Integer, "Trades in the interval.", null: false
      field :bid_close, Float, "The best bid when the bar was last written, in the quote currency."
      field :ask_close, Float, "The best ask when the bar was last written, in the quote currency."
    end
  end
end
