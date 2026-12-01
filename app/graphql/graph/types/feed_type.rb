module Graph
  module Types
    class FeedType < BaseObject
      description "One exchange's WebSocket feed, as the feeds process last saw it."

      field :exchange, String, null: false
      field :state, String, "idle, connected or reconnecting.", null: false
      field :connected_at, GraphQL::Types::ISO8601DateTime, "When the current connection opened."
      field :last_message_at, GraphQL::Types::ISO8601DateTime, "When it last heard anything, heartbeats included."
      field :age_seconds, Float, "Seconds since it last heard anything: the reading's age."
      field :messages, Integer, "Messages heard, counted since the feed was first run.", null: false
      field :reconnects, Integer, "Connections that failed or were given up on.", null: false
      field :gaps, Integer, "Of those, ones given up on for a missed sequence.", null: false
      field :last_error, String, "Why the last connection failed."

      def age_seconds = object.age
    end
  end
end
