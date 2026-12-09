# Metadata for a prediction market contract on Kalshi or Polymarket (docs/prediction-markets.md): its
# event, question, outcome, complementary token, close/resolution times, and settlement payout.
class PredictionContract < ApplicationRecord
  STATUSES = %w[open closed settled].freeze
  UPDATE_COLUMNS = %i[market_id event_id question outcome counterpart_symbol close_at resolved_at status
                      settlement_price metadata updated_at].freeze
  FIELDS = %i[symbol event_id question outcome counterpart_symbol close_at resolved_at metadata].freeze

  belongs_to :market, optional: true

  attribute :settlement_price, ExactDecimal.new

  validates :exchange, :symbol, :event_id, :question, :outcome, presence: true
  validates :status, presence: true, inclusion: { in: STATUSES }

  scope :on, ->(exchange) { where(exchange: exchange) }
  scope :open_contracts, -> { where(status: "open") }
  scope :settled, -> { where(status: "settled") }
  scope :for_event, ->(event_id) { where(event_id: event_id) }
  scope :ordered, -> { order(:close_at, :exchange, :symbol) }

  # Bulk-upserts contract metadata for `exchange` in one statement and links any matching Market rows.
  # Accepts either flat contract hashes or catalog listings with a nested `:contract` hash.
  def self.record!(exchange, contracts, now: Time.current)
    return 0 if contracts.empty?

    symbols = contracts.map { |entry| entry.fetch(:symbol) }
    market_ids = Market.on(exchange).where(symbol: symbols).pluck(:symbol, :id).to_h
    rows = contracts.map { |entry| build_row(exchange, entry, market_ids, now) }
    upsert_all(rows, unique_by: %i[exchange symbol], update_only: UPDATE_COLUMNS, record_timestamps: false)
    rows.size
  end

  def settled? = status == "settled"
  def settlement_decimal = ExactDecimal.new.cast(settlement_price)

  def self.build_row(exchange, entry, market_ids, now)
    attrs = entry[:contract] ? entry[:contract].merge(symbol: entry[:symbol]) : entry
    { exchange: exchange, market_id: market_ids[attrs[:symbol]], status: attrs[:status] || "open",
      settlement_price: ExactDecimal.new.serialize(attrs[:settlement_price]), metadata: {},
      created_at: now, updated_at: now }.merge(attrs.slice(*FIELDS))
  end
  private_class_method :build_row
end
