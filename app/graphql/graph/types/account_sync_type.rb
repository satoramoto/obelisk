module Graph
  module Types
    class AccountSyncType < BaseObject
      description "Read-only history connection and last import status. Contains no credentials."
      field :venue, String, "coinbase or kraken.", null: false
      field :connected, Boolean, "Whether this app has key configuration; permission is verified during import.",
            null: false
      field :state, String, "not_connected, ready, syncing, complete or failed.", null: false
      field :last_synced_at, GraphQL::Types::ISO8601DateTime, "UTC time the entire venue import last succeeded."
      field :started_at, GraphQL::Types::ISO8601DateTime, "UTC time the latest import began."
      field :fills_added, Integer, "New exchange fills saved by the latest import.", null: false
      field :transactions_added, Integer, "New Coinbase app transactions saved by the latest import.", null: false
      field :error, String, "Why the latest import failed; previously saved history remains available."
    end
  end
end
