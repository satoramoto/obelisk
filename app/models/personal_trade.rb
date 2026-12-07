# A read-only union of private exchange fills and regular Coinbase app transactions. Both sources
# keep their original messages in their own tables. Public market trades never enter this view.
class PersonalTrade < ApplicationRecord
  self.table_name = "fills"
  HISTORY_SQL = <<~SQL.freeze
    SELECT 'fill:' || CAST(id AS TEXT) AS id, venue,
           CASE WHEN venue = 'coinbase' THEN 'advanced_trade' ELSE venue END AS source,
           side, 'completed' AS status, base, quote, quantity, price, fee, fee_asset,
           CAST(NULL AS TEXT) AS reported_value, executed_at
    FROM fills
    UNION ALL
    SELECT 'transaction:' || CAST(id AS TEXT) AS id, 'coinbase' AS venue, 'coinbase_app' AS source,
           kind AS side, status, currency AS base, native_currency AS quote, amount AS quantity,
           CAST(NULL AS TEXT) AS price, CAST(NULL AS TEXT) AS fee, CAST(NULL AS TEXT) AS fee_asset,
           native_amount AS reported_value, executed_at
    FROM account_transactions
  SQL

  attribute :id, :string
  attribute :source, :string
  attribute :status, :string
  scope :recorded, -> { from("(#{HISTORY_SQL}) fills") }
  SOURCES = { "advanced_trade" => "Coinbase Advanced", "coinbase_app" => "Coinbase app", "kraken" => "Kraken" }.freeze

  %i[quantity price fee reported_value].each { |name| attribute name, ExactDecimal.new }
  attribute :executed_at, :datetime

  scope :recent, -> { order(executed_at: :desc, id: :desc) }
  scope :on, ->(venue) { where(venue: venue) }
  scope :with_side, ->(side) { where(side: side) }
  scope :matching, lambda { |query|
    text = "%#{sanitize_sql_like(query.upcase)}%"
    where("UPPER(base) LIKE ? OR UPPER(quote) LIKE ?", text, text)
  }

  def readonly? = true
  def source_name = SOURCES.fetch(source, source)
  def symbol = "#{base}-#{quote}"
  def quantity = self[:quantity]&.abs

  # Fill value is ours (quantity × execution price, before fees); Coinbase app value is the native
  # amount it reports. Both display as positive magnitudes beside the explicitly named buy/sell side.
  def value = reported_value&.abs || (quantity * price if price)
  def value_kind = reported_value ? "reported" : "calculated"
  def fee_currency = fee_asset.presence || quote
end
