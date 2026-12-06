module Graph
  module Types
    class BackfillRunType < BaseObject
      description "The latest bounded trade backfill."
      field :id, ID, "Database identifier of this backfill run.", null: false
      field :from, GraphQL::Types::ISO8601DateTime, "Start of the requested UTC window.", null: false
      field :to, GraphQL::Types::ISO8601DateTime, "End of the requested UTC window.", null: false
      field :state, String, "reading, complete or stopped.", null: false
      field :markets, GraphQL::Types::JSON,
            "Markets in queue order, with trades read, trades saved, minutes added and crowded instants skipped.",
            null: false
      field :updated_at, GraphQL::Types::ISO8601DateTime, "When progress or priority last changed.", null: false
    end
  end
end
