module Desk::HistoryLayout
  def history
    { **Desk::History.new(state).props, **frame("history", Desk::FULL_W, Desk::MAIN_H),
      attrs: { id: "desk-history", "data-widget": "history" } }
  end

  private

  def history_version
    state.history? || state.expanded == "history" ? AccountHistory.version : []
  end
end
