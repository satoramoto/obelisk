module Graph
  module Types
    class RelativeCellType < BaseObject
      field :benchmark, String, "Column's benchmark market symbol.", null: false
      field :return_bps, Float,
            "Row minus column log return at the latest closed candle, basis points; null if missing."
    end

    class RelativeMatrixRowType < BaseObject
      field :symbol, String, "Row's asset market symbol.", null: false
      field :cells, [ RelativeCellType ], "Relative returns against every watched market on this venue and quote.",
            null: false
    end

    class PairMovementType < BaseObject
      field :from, GraphQL::Types::ISO8601DateTime, "Start of the aligned window, UTC.", null: false
      field :to, GraphQL::Types::ISO8601DateTime, "Latest closed candle boundary, UTC.", null: false
      field :seconds, Integer, "Duration of each candle, seconds.", null: false
      field :symbols, [ String ], "Watched symbols in matrix row and column order.", null: false
      field :matrix, [ RelativeMatrixRowType ], "All-pairs relative log returns at to, in basis points. Ours.",
            null: false
      field :chain, MarkovChainType, "Historical relative-state transitions for one ordered pair. Ours." do
        argument :asset, String, "Row's asset symbol."
        argument :benchmark, String, "Column's benchmark symbol, different from asset."
      end

      def chain(**options)
        object.chain(**options)
      rescue ArgumentError => e
        raise GraphQL::ExecutionError, e.message
      end
    end
  end
end
