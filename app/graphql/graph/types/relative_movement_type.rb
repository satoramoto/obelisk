module Graph
  module Types
    class RelativeMovementType < BaseObject
      description "One watched coin versus a benchmark. Returns and regression estimates are calculated by Obelisk."

      field :symbol, String, "The coin's exchange symbol.", null: false
      field :exchange, String, "The source exchange for both series.", null: false
      field :benchmark, String, "The benchmark's exchange symbol.", null: false
      field :status, String, "ready, stale, insufficient_history, or constant_benchmark.", null: false
      field :observed_from, GraphQL::Types::ISO8601DateTime, "End of the first matched closed minute, UTC."
      field :observed_to, GraphQL::Types::ISO8601DateTime, "End of the last matched closed minute, UTC."
      field :matched_minutes, Integer, "Count of minutes with a positive finite close in both series.", null: false
      field :return_samples, Integer, "Count of matched returns between adjacent minutes.", null: false
      field :training_samples, Integer, "Matched minute returns used to fit, excluding the newest.", null: false
      field :coverage, Float, "Fraction of possible minute returns actually observed, from 0 to 1.", null: false
      field :asset_return_pct, Float, "Coin price change between observed endpoints, percent."
      field :benchmark_return_pct, Float, "Benchmark price change between the same endpoints, percent."
      field :relative_return_pct, Float, "Change in the coin/benchmark price ratio between endpoints, percent."
      field :beta, Float,
            "Slope of coin log returns on benchmark log returns, dimensionless. At least 60 training samples."
      field :correlation, Float, "Pearson correlation of training minute log returns, from -1 to 1."
      field :latest_at, GraphQL::Types::ISO8601DateTime, "End of the newest matched minute return, UTC."
      field :latest_return_bps, Float, "Newest observed coin minute log return, basis points."
      field :expected_return_bps, Float, "Fitted coin log return for the newest benchmark return, basis points."
      field :residual_bps, Float, "Newest observed minus fitted coin minute log return, basis points."
    end
  end
end
