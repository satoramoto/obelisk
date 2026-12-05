module Graph
  module Types
    class TradeType < BaseObject
      description "One trade on a market, as its exchange sent it. SQLite keeps the last 15 minutes; PostgreSQL " \
                  "keeps every trade, back to each market's first as its history is read."

      field :exchange, String, "coinbase, kraken, cryptocom or gate.", null: false
      field :trade_id, String, "The exchange's id for the trade.", null: false
      field :side, String, "buy or sell, as the exchange reports it (docs/feeds.md says whose side).", null: false
      field :price, Float, "In the quote currency.", null: false
      field :size, Float, "In the base currency.", null: false
      field :traded_at, GraphQL::Types::ISO8601DateTime, "When the exchange says it traded.", null: false

      def exchange = object.market.exchange
    end
  end
end
