module Graph
  module Types
    class DecimalType < GraphQL::Schema::Scalar
      description "An exact decimal as text (\"0.123456789012345678\"), never a float: what money is in Obelisk."

      def self.coerce_result(value, _context) = value.to_s("F")
      def self.coerce_input(value, _context) = BigDecimal(value)
    end
  end
end
