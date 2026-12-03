module Graph
  module Types
    class LeadType < BaseObject
      description "One exchange's price moving before another's: the lag at which their one-second changes in mid " \
                  "price correlate most, over the last 15 minutes. Ours; a hint, not a rule."

      field :leader, String, "The exchange that moves first.", null: false
      field :follower, String, "The exchange that follows.", null: false
      field :lag_seconds, Integer, "How many seconds later the follower moves.", null: false
      field :correlation, Float, "The correlation at that lag, from −1 to 1.", null: false
    end
  end
end
