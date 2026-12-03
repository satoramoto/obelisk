module Graph
  module Types
    class CostBasisType < BaseObject
      description "Satoshi's cost basis under one strategy, worked out by Obelisk from their fills " \
                  "(docs/cost-basis.md). Ask for several at once with aliases to compare FIFO, LIFO and HIFO."

      field :strategy, StrategyType, "Which lot each sell closed first.", null: false
      field :pooling, PoolingType, "Which lots each sell could close.", null: false
      field :realized, DecimalType, "Gain on every covered disposal, in dollars.", null: false
      field :realized_short_term, DecimalType, "The part held a year or less, in dollars.", null: false
      field :realized_long_term, DecimalType, "The part held more than a year, in dollars.", null: false
      field :open_cost, DecimalType, "What the coins still held cost, in dollars.", null: false
      field :open_lots, [ LotType ], "The lots still held, oldest first.", null: false
      field :disposals, [ DisposalType ], "Every part of every sell, in the order sold.", null: false
      field :warnings, [ String ], "Fills left out or counted in part, and why.", null: false

      def realized_short_term = object.realized("short")
      def realized_long_term = object.realized("long")
      def warnings = object.warnings.map { |warning| "#{warning.venue} #{warning.fill_id}: #{warning.text}" }
    end
  end
end
