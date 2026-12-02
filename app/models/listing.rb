# One market an exchange lists, as its own catalog says (Exchange::*#catalog, docs/feeds.md,
# "Catalogs"): what the pair browser offers. Listing a market streams nothing; a Watch on its pair does.
class Listing < ApplicationRecord
  validates :exchange, presence: true, inclusion: { in: Exchange::NAMES }
  validates :symbol, :base, :quote, presence: true

  scope :on, ->(exchange) { where(exchange: exchange) }
  scope :trading, ->(base, quote) { where(base: base.upcase, quote: quote.upcase) }
  scope :quoted_in, ->(quote) { quote ? where(quote: quote.upcase) : all }
  # Pairs whose base or asset name contains `query`, any case.
  scope :matching, lambda { |query|
    needle = "%#{sanitize_sql_like(query.to_s.strip.downcase)}%"
    query.to_s.strip.empty? ? all : where("LOWER(base) LIKE :needle OR LOWER(name) LIKE :needle", needle: needle)
  }

  # Adds or updates one exchange's listings ({ symbol:, base:, quote:, name: }), one statement.
  def self.list!(exchange, rows, now: Time.current)
    return if rows.empty?

    upsert_all(rows.map do |row|
      row.slice(:symbol, :base, :quote, :name).merge(exchange: exchange, created_at: now, updated_at: now)
    end,
               unique_by: %i[exchange symbol], update_only: %i[base quote name updated_at], record_timestamps: false)
  end

  # Makes one exchange's listings what its catalog says: adds and updates `rows`, and removes what it
  # no longer lists. An empty catalog is a failed read, not every market delisted, so it changes nothing.
  def self.record!(exchange, rows, now: Time.current)
    return 0 if rows.empty?

    transaction do
      list!(exchange, rows, now: now)
      on(exchange).where.not(symbol: rows.pluck(:symbol)).delete_all
    end
    rows.size
  end
end
