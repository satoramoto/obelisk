# Presentation only. AccountHistory owns the bounded reads shared with GraphQL.
class Desk::History
  def initialize(state)
    @selection = state.history_selection
    @history = AccountHistory.new(venue: { "CB" => "coinbase", "KR" => "kraken" }[@selection["history-venue"]],
                                  side: @selection["history-side"]&.downcase, query: @selection["history-q"],
                                  page: @selection["history-page"] || 1)
  end

  def props
    { rows: @history.entries.map { |row| row_props(row) }, accounts: @history.accounts.map { |a| account_props(a) },
      total: @history.total, page: @history.current_page, pages: @history.pages, query: @history.query,
      venue: @history.venue ? Parts::VenueTag::CODES.fetch(@history.venue) : "All",
      side: @history.side&.capitalize || "All" }
  end

  private

  def row_props(row)
    { id: row.id, venue: Parts::VenueTag::CODES.fetch(row.venue), source: row.source_name, side: row.side,
      status: row.status, at: timestamp(row.executed_at), base: row.base, quote: row.quote,
      **amounts(row),
      fee_currency: row.fee_currency, value_kind: row.value_kind }
  end

  def amounts(row)
    %i[quantity price fee value].index_with { |name| row.public_send(name)&.to_s("F") }
  end

  def account_props(account)
    { venue: Parts::VenueTag::CODES.fetch(account[:venue]),
      name: account[:venue] == "coinbase" ? "Coinbase · Advanced + app" : "Kraken", state: account[:state],
      last_sync: timestamp(account[:last_synced_at]), error: account[:error] }
  end

  def timestamp(time) = time&.utc&.strftime("%Y-%m-%d %H:%M:%S")
end
