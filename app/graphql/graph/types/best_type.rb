module Graph
  module Types
    class BestType < BaseObject
      description "The best price on one side across exchanges, and whose it is."

      field :price, Float, "In the quote currency.", null: false
      field :exchange, String, null: false

      def price = object.first
      def exchange = object.last
    end
  end
end
