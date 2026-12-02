# The pair browser's catalog: every pair the exchanges list (Listing), one row a pair, with the venues
# that list it and whether it is watched. Searched by base or asset name and by quote currency, then
# trimmed to LIMIT rows: watched pairs first, then an exact base match, then the most venues. Two
# statements, however large the catalog.
class PairCatalog
  QUOTES = %w[USD USDC USDT EUR BTC All].freeze
  LIMIT = 60

  Row = Data.define(:symbol, :name, :venues, :watched)

  def initialize(query: "", quote: "USD", watched: Pair.watched.map(&:symbol))
    @query = query.to_s.strip
    @quote = quote == "All" ? nil : quote
    @watched = watched.to_set
  end

  # The rows to draw, best first.
  def rows = all.sort_by { |row| rank(row) }.first(LIMIT)

  # How many pairs match, before trimming.
  delegate :size, to: :all

  # When the newest catalog was read; nil before any has.
  def self.read_at = Listing.maximum(:updated_at)

  private

  def all
    @all ||= listings.group_by { |base, quote| "#{base}-#{quote}" }.map do |symbol, rows|
      venues = Exchange::NAMES.select { |name| rows.any? { |row| row[2] == name } }
      Row.new(symbol: symbol, name: name(rows), venues: venues.map { |name| Parts::VenueTag::CODES.fetch(name) },
              watched: @watched.include?(symbol))
    end
  end

  def listings = Listing.matching(@query).quoted_in(@quote).pluck(:base, :quote, :exchange, :name)

  # The asset's name as an exchange gives it (Coinbase does), else ours, else its code.
  def name(rows)
    base = rows.first.first
    rows.filter_map(&:last).first || Desk::Quotes::NAMES.fetch(base, base)
  end

  def rank(row)
    base = row.symbol.split("-").first
    [ row.watched ? 0 : 1, base.casecmp?(@query) ? 0 : 1, -row.venues.size, row.symbol ]
  end
end
