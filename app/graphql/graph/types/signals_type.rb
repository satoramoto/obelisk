module Graph
  module Types
    class SignalsType < BaseObject
      description "What a trading bot reads about a pair over the last `window` seconds: price, flow, " \
                  "volatility and the cross-exchange spread (docs/timescale.md). Ours, from the exchanges' " \
                  "trades and tickers."

      field :window, Integer, "Seconds covered.", null: false
      field :from, GraphQL::Types::ISO8601DateTime, "The window's start.", null: false
      field :to, GraphQL::Types::ISO8601DateTime, "The window's end: now.", null: false
      field :trades, Integer, "Trades across exchanges.", null: false
      field :volume, Float, "Size traded across exchanges, in the base currency.", null: false
      field :vwap, Float, "Volume-weighted average price across exchanges, in the quote currency."
      field :imbalance, Float, "(buy − sell) / (buy + sell) volume across exchanges, from −1 to 1."
      field :volatility_bps, Float, "Realized volatility: √Σr² of the one-second VWAP's log returns, in basis points."
      field :large_trades, Integer, "Trades whose price × size is at least $50,000.", null: false
      field :large_notional, Float, "Those trades' price × size summed, in the quote currency.", null: false
      field :venues, [ VenueSignalsType ], "Each exchange that traded, most volume first.", null: false
      field :cross, CrossType, "The latest second's best bid and ask across exchanges, if within the last 5 seconds."
    end
  end
end
