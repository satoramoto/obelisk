# Arbitrage across exchanges (docs/arbitrage.md): what one coin's books on every exchange we watch say
# about buying it on one and selling it on another, now and over time. Read-only: nothing here trades.
#
# A coin is compared across its markets quoted in dollars: USD, and USDC and USDT turned into USD at
# the rate a watched USDC-USD or USDT-USD market gives (Arbitrage::Dollars). Every figure is ours,
# worked out from the books and tickers the feeds saved.
module Arbitrage
  # The quotes a coin is compared across.
  DOLLARS = %w[USD USDC USDT].freeze
  # A book older than this is left out: a feed that has stopped would show gaps that are not there.
  FRESH = 10.seconds

  module_function

  # The coins the watchlist names on two or more exchanges' dollar markets, in watchlist order.
  def bases(pairs = Pair.watched) = pairs.select { |pair| DOLLARS.include?(pair.quote) }.map(&:base).uniq

  # (to − from) / from, in basis points.
  def bps(from, to) = (to - from) / from * 10_000
end
