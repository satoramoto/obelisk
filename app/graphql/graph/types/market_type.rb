module Graph
  module Types
    class MarketType < BaseObject
      description "A market we watch: one exchange's symbol for a pair."

      field :id, ID, null: false
      field :exchange, String, "coinbase, kraken, cryptocom or gate.", null: false
      field :symbol, String, "The exchange's own symbol, as BTC-USD, BTC/USD or BTC_USD.", null: false
      field :base, String, "What is bought and sold, as BTC.", null: false
      field :quote, String, "What it is priced in, as USD.", null: false
      field :asset_class, String, "crypto today; commodities later.", null: false
      # Joined onto the statement that read the market (Market.with_ticker).
      field :ticker, TickerType, "Its latest ticker; null until the feed has heard one."
    end
  end
end
