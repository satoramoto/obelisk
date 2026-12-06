module Graph
  module Types
    class TransitionCellType < BaseObject
      field :state, String, "Next relative-return state.", null: false
      field :count, Integer, "Observed adjacent transitions to this state, count.", null: false
      field :probability, Float, "Count divided by this row's transitions, 0–1; null for an unobserved row."
    end

    class TransitionRowType < BaseObject
      field :state, String, "Starting relative-return state.", null: false
      field :count, Integer, "Observed transitions leaving this state, including self-transitions, count.", null: false
      field :cells, [ TransitionCellType ], "Next-state counts and empirical probabilities.", null: false
    end

    class RelativeSampleType < BaseObject
      field :at, GraphQL::Types::ISO8601DateTime, "Candle closing time, UTC.", null: false
      field :return_bps, Float, "Change in log(asset/benchmark), in basis points; null at a gap."
      field :state, String, "Underperforming, tracking or outperforming; null at a gap."
    end

    class MarkovChainType < BaseObject
      field :samples, Integer, "Observed matched relative returns, count.", null: false
      field :expected_samples, Integer, "Possible returns in the requested window, count.", null: false
      field :coverage, Float, "Observed divided by possible returns, 0–1.", null: false
      field :transitions, Integer, "Observed transitions between adjacent candles, count.", null: false
      field :latest_at, GraphQL::Types::ISO8601DateTime, "Last observed relative-return closing time, UTC."
      field :latest_return_bps, Float, "Last observed log-relative return, basis points."
      field :latest_state, String, "Last observed relative-return state."
      field :stale, Boolean, "Whether the latest closed candle has no matched return.", null: false
      field :rows, [ TransitionRowType ], "Empirical first-order transition matrix; no smoothing.", null: false
      field :history, [ RelativeSampleType ], "Every matched candle return in the bounded window, oldest first.",
            null: false
      field :timeline, [ RelativeSampleType ], "Last 120 candle slots, oldest first; gaps remain null.", null: false
    end
  end
end
