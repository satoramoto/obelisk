# A bounded page of the user's buys and sells, shared by GraphQL and the Desk. The union keeps paging
# and counts one statement each even when both Coinbase histories and Kraken are present.
class AccountHistory
  VENUES = %w[coinbase kraken].freeze
  SIDES = %w[buy sell].freeze
  PAGE_SIZE = 50

  def self.version = [ Fill, AccountTransaction, AccountSync ].map { |model| model.maximum(:updated_at)&.to_f }

  attr_reader :venue, :side, :query, :page, :limit

  def initialize(**options)
    @venue = options[:venue].presence_in(VENUES)
    @side = options[:side].presence_in(SIDES)
    @query = options[:query].to_s.strip.first(40)
    @page = options.fetch(:page, 1).to_i.clamp(1, 100_000)
    @limit = options.fetch(:limit, PAGE_SIZE).to_i.clamp(1, 100)
  end

  def total = @total ||= scope.count
  def pages = [ (total.to_f / limit).ceil, 1 ].max
  def current_page = [ page, pages ].min
  def entries = @entries ||= scope.recent.offset((current_page - 1) * limit).limit(limit).to_a
  def accounts = @accounts ||= AccountSync.statuses

  private

  def scope
    @scope ||= begin
      rows = PersonalTrade.recorded
      rows = rows.on(venue) if venue
      rows = rows.with_side(side) if side
      rows = rows.matching(query) if query.present?
      rows
    end
  end
end
