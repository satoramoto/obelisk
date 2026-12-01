module Graph
  module Types
    class VenueSizeType < BaseObject
      description "One exchange's size at a price."

      field :exchange, String, null: false
      field :size, Float, "In the base currency.", null: false
    end

    class LevelType < BaseObject
      description "One price of the aggregated book, with the size there across exchanges."

      field :price, Float, "In the quote currency.", null: false
      field :size, Float, "Across exchanges, in the base currency.", null: false
      field :venues, [ VenueSizeType ], "Each exchange's part.", null: false

      def venues = object.venues.map { |exchange, size| { exchange: exchange, size: size } }
    end
  end
end
