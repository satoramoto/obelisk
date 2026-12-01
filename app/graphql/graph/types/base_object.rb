module Graph
  module Types
    class BaseObject < GraphQL::Schema::Object
      # The longest list a field gives.
      MAX = 1000
    end
  end
end
