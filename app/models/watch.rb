# A pair the person watches (BTC against USD). The feeds subscribe to every exchange's listing of a
# watched pair, and to nothing else: Obelisk never streams the whole market.
class Watch < ApplicationRecord
  validates :base, :quote, presence: true

  scope :ordered, -> { order(:created_at, :id) }

  # Watches a pair; watching it twice is one watch.
  def self.start!(base, quote) = create_or_find_by!(base: base.upcase, quote: quote.upcase)

  def self.stop!(base, quote) = where(base: base.upcase, quote: quote.upcase).delete_all

  # The symbols each exchange's feed should be subscribed to: every listing of a watched pair, one
  # statement. Every exchange is a key, with [] when it lists none of them.
  def self.symbols_by_exchange
    rows = Listing.joins("INNER JOIN watches ON watches.base = listings.base AND watches.quote = listings.quote")
                  .order(:exchange, :symbol).pluck(:exchange, :symbol)
    Exchange::NAMES.index_with { |name| rows.filter_map { |exchange, symbol| symbol if exchange == name } }
  end

  # What the Desk's ETag needs to change when a watch is added or removed.
  def self.version = [ count, maximum(:updated_at)&.to_f ]

  def pair = Pair.new(base, quote)
end
