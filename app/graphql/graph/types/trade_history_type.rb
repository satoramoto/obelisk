module Graph
  module Types
    class TradeHistoryType < BaseObject
      description "A filtered, paginated private buy-and-sell history. All amounts remain exact decimal text."
      field :total, Integer, "Number of records matching the filters, across all pages.", null: false
      field :current_page, Integer, "Current one-based page, clamped to the available history.", null: false
      field :pages, Integer, "Number of pages; an empty result has one page.", null: false
      field :entries, [ PersonalTradeType ], "History records, newest first, at most 100 per page.", null: false
      field :accounts, [ AccountSyncType ], "The two supported exchange connections and their import state.",
            null: false
    end
  end
end
