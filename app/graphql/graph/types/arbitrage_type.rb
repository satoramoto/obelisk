module Graph
  module Types
    class ArbitrageType < BaseObject
      description "One coin across the exchanges' dollar markets (USD, USDC, USDT), now: each book's top and " \
                  "depth in USD, the routes between them, the gaps they opened and each book's lean. Ours, worked " \
                  "out from the books the feeds saved; the fees are the person's (config/fees.yml). Read-only."

      field :base, String, "The coin, such as PEARL.", null: false
      field :at, GraphQL::Types::ISO8601DateTime, "When it was worked out. Books older than ten seconds are left out.",
            null: false
      field :venues, [ ArbitrageVenueType ], "Each exchange's book for the coin, in USD.", null: false
      field :fees, [ FeeType ], "The taker fee set for each exchange.", null: false
      field :routes, [ RouteType ], "Every pair of exchanges whose books are deep enough for the size, widest first.",
            null: false do
        argument :size, Integer, "Dollars bought on the first exchange and sold, as coins, on the second.",
                 required: false, default_value: 1000
      end
      field :ladder, [ RouteType ], "The widest route at each of $1k, $5k, $25k and $100k, where one is deep " \
                                    "enough.", null: false
      field :gaps, [ GapType ], "The times one exchange's bid stood above another's ask for $1k or more, newest " \
                                "first.", null: false do
        argument :hours, Integer, "How far back, in hours, at most 168.", required: false, default_value: 24
      end
      field :lean, [ LeanType ], "Which way each book leans near its top.", null: false do
        argument :band, String, "How far from the mid to count: 10bp, 50bp or 1%.",
                 required: false, default_value: "50bp"
      end
      field :leads, [ LeadType ], "Which exchange's price moves first, over the last 15 minutes of quotes.",
            null: false

      def fees = object.fees.to_h.map { |exchange, bps| { exchange: exchange, bps: bps&.to_f } }
      def routes(size:) = object.routes(size.clamp(1, 10_000_000)).sort_by { |route| -route.gross_bps }
      def ladder = object.by_size.values.compact

      def gaps(hours:)
        Dislocation.of(object.base).since(object.at - hours.clamp(1, 168).hours).newest_first.limit(MAX).map do |gap|
          { gap: gap, fees: object.fees, at: object.at }
        end
      end

      def lean(band:) = Arbitrage::Lean.new(object.venues, band: band).rows
      def leads = Arbitrage::LeadLag.new(object.base, now: object.at).leads
    end
  end
end
