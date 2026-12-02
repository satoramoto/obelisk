# What a new database starts with, safe to run again (bin/rails db:seed): the markets in
# config/markets.yml listed, and their pairs watched, so the feeds have something to hear before the
# first catalog is read. Seeding adds; it never removes a watch or a listing.
Market.configured.each do |name, symbols|
  exchange = Exchange.named(name, symbols)
  listings = symbols.map do |symbol|
    base, quote = exchange.pair(symbol)
    { symbol: symbol, base: base, quote: quote, name: nil }
  end
  Listing.list!(name, listings)
  listings.each { |listing| Watch.start!(listing[:base], listing[:quote]) }
end
