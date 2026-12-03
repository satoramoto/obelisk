module Graph
  module Types
    class BarType < BaseObject
      description "One exchange's trades in one bucket (1s, 1m or 1h), from TimescaleDB's continuous aggregates. " \
                  "Ours, worked out from the exchange's trades."

      field :exchange, String, "coinbase, kraken, cryptocom or gate.", null: false
      field :time, GraphQL::Types::ISO8601DateTime, "When the bucket opens.", null: false
      field :open, Float, "The first trade's price, in the quote currency.", null: false
      field :high, Float, "The highest trade price.", null: false
      field :low, Float, "The lowest trade price.", null: false
      field :close, Float, "The last trade's price.", null: false
      field :vwap, Float, "Volume-weighted average price: notional / volume."
      field :volume, Float, "Size traded, in the base currency.", null: false
      field :notional, Float, "Price × size summed, in the quote currency.", null: false
      field :buy_volume, Float, "Size traded on the buy side, as the exchange reports sides.", null: false
      field :sell_volume, Float, "Size traded on the sell side.", null: false
      field :imbalance, Float, "(buy − sell) / (buy + sell) volume, from −1 to 1."
      field :trades, Integer, "Trades in the bucket.", null: false
      field :large_trades, Integer, "Trades whose price × size is at least $50,000.", null: false
      field :large_notional, Float, "Those trades' price × size summed, in the quote currency.", null: false

      def exchange = object.market.exchange
      def time = object.bucket
    end
  end
end
