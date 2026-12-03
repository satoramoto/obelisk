# What one unit of each dollar quote is worth in USD: USD is 1; USDC and USDT are the mid of a
# watched USDC-USD or USDT-USD market's ticker (the freshest, on any exchange), or taken at par, and
# marked so, when none is watched. One statement.
class Arbitrage::Dollars
  STABLE = Arbitrage::DOLLARS - %w[USD]

  def initialize(now: Time.current)
    @rates = Ticker.joins(:market).where(markets: { base: STABLE, quote: "USD" })
                   .where(observed_at: (now - Arbitrage::FRESH)..).order(:observed_at)
                   .pluck("markets.base", :bid, :ask).to_h { |base, bid, ask| [ base, (bid + ask) / 2 ] }
  end

  # USD per unit of `quote`.
  def rate(quote) = quote == "USD" ? 1.0 : @rates.fetch(quote, 1.0)

  # Whether `quote` is taken at par because no market gives its rate.
  def par?(quote) = quote != "USD" && !@rates.key?(quote)
end
