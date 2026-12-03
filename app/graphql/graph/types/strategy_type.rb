module Graph
  module Types
    class StrategyType < GraphQL::Schema::Enum
      description "Which lot a sell closes first."

      value "FIFO", "The oldest lot.", value: "fifo"
      value "LIFO", "The newest lot.", value: "lifo"
      value "HIFO", "The lot that cost the most for each coin.", value: "hifo"
    end
  end
end
