# The query API: what the feeds have saved, for the market view and for agents to read, as opal's
# plane serves its own (opal: plane/app/graphql/README.md, whose rules hold here). Nothing writes.
# A query costs a fixed number of statements however many rows come back; test/graphql holds it.
module Graph
  class Schema < GraphQL::Schema
    MAX_DEPTH = 8
    MAX_COMPLEXITY = 50_000
    SECONDS = 10

    query Types::QueryType
    use GraphQL::Schema::Timeout, max_seconds: SECONDS

    max_depth MAX_DEPTH
    max_complexity MAX_COMPLEXITY
    validate_max_errors 20

    def self.sdl = @sdl ||= to_definition
  end
end
