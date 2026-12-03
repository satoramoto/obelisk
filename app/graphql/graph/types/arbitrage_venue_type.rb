module Graph
  module Types
    class ArbitrageVenueType < BaseObject
      description "One exchange's book for a coin, in USD: a USDC or USDT market is converted at its USD rate."

      field :exchange, String, "coinbase, kraken, cryptocom or gate.", null: false
      field :symbol, String, "The exchange's own symbol for the market.", null: false
      field :quote, String, "The market's quote currency: USD, USDC or USDT.", null: false
      field :bid, Float, "The best bid, in USD.", null: false
      field :ask, Float, "The best ask, in USD.", null: false
      field :spread_bps, Float, "(ask − bid) / mid, in basis points.", null: false
      field :bid_depth, Float, "Dollars bid within 1% of the mid.", null: false
      field :ask_depth, Float, "Dollars offered within 1% of the mid.", null: false
      field :at_par, Boolean, "Whether a USDC or USDT quote was taken as one dollar, for want of a watched " \
                              "USDC-USD or USDT-USD ticker.", null: false
      field :observed_at, GraphQL::Types::ISO8601DateTime, "When the book was saved.", null: false

      def bid_depth = object.depth(:bids, Arbitrage::Ladder::DEPTH_BPS)
      def ask_depth = object.depth(:asks, Arbitrage::Ladder::DEPTH_BPS)
      def at_par = object.par?
    end
  end
end
