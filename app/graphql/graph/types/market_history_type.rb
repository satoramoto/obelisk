module Graph
  module Types
    class MarketHistoryType < BaseObject
      description "Lifetime trade history backfill progress for one market across its exchange's REST archive."

      field :exchange, String, "Exchange identifier (e.g. coinbase, kraken, gate, cryptocom).", null: false
      field :symbol, String, "Exchange market symbol (e.g. BTC-USD, BTC/USD).", null: false
      field :direction, String, "Paging direction used by this exchange (backward or forward).", null: false
      field :complete, Boolean, "Whether the initial lifetime history read has finished.", null: false
      field :source_exhausted, Boolean, "Whether the exchange returned no further historical trades.", null: false
      field :oldest_traded_at, GraphQL::Types::ISO8601DateTime, "UTC timestamp of the oldest trade saved."
      field :newest_traded_at, GraphQL::Types::ISO8601DateTime, "UTC timestamp of the newest trade saved."
      field :completed_at, GraphQL::Types::ISO8601DateTime, "UTC timestamp when the lifetime read finished."
      field :pages, Integer, "Total REST pages requested so far (including retries after failure).", null: false
      field :trades_read, Integer, "Total trades returned by the exchange across all pages.", null: false
      field :trades_saved, Integer, "Total new trades inserted into the trades table.", null: false
      field :candles_added, Integer, "Total minute candles built and inserted from historical trades.", null: false
      field :last_error, String, "Class and message of the most recent page failure, if any."
      field :last_error_at, GraphQL::Types::ISO8601DateTime, "UTC timestamp of the most recent page failure."

      def exchange = object.market.exchange
      def symbol = object.market.symbol
      def complete = object.complete?
      def source_exhausted = object.source_exhausted?
    end
  end
end
