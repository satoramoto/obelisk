# One exchange's book for a coin, in USD (Arbitrage::Dollars): its levels as the feeds last saved them
# (BookSnapshot), each price times its quote's rate. Sizes stay in the coin.
class Arbitrage::Venue
  attr_reader :exchange, :symbol, :quote, :bids, :asks, :observed_at, :rate

  # The fresh books of `base`'s dollar markets, one statement: [Venue], by exchange.
  def self.of(base, dollars:, now: Time.current)
    BookSnapshot.joins(:market).includes(:market)
                .where(markets: { base: base.upcase, quote: Arbitrage::DOLLARS })
                .where(observed_at: (now - Arbitrage::FRESH)..).order("markets.exchange", "markets.quote")
                .map { |snapshot| new(snapshot, dollars) }
                .reject(&:empty?)
  end

  def initialize(snapshot, dollars)
    market = snapshot.market
    @exchange = market.exchange
    @symbol = market.symbol
    @quote = market.quote
    @rate = dollars.rate(quote)
    @par = dollars.par?(quote)
    @bids = convert(snapshot.bids)
    @asks = convert(snapshot.asks)
    @observed_at = snapshot.observed_at
  end

  def empty? = bids.empty? || asks.empty?
  def par? = @par

  def bid = bids.first.first
  def ask = asks.first.first
  def mid = (bid + ask) / 2
  def spread_bps = (ask - bid) / mid * 10_000

  # Dollars resting within `bps` of the mid on one side.
  def depth(side, bps)
    edge = mid * (1 + ((side == :bids ? -bps : bps) / 10_000.0))
    levels = side == :bids ? bids.take_while { |price, _| price >= edge } : asks.take_while { |price, _| price <= edge }
    levels.sum { |price, size| price * size }
  end

  # How much of the coin `dollars` buys from the asks; nil when the book saved is too shallow.
  def buys(dollars) = walk(asks, dollars) { |price, size| [ price * size, size, 1.0 / price ] }

  # What selling `coins` into the bids brings, in dollars; nil when the book saved is too shallow.
  def sells(coins) = walk(bids, coins) { |price, size| [ size, price * size, price ] }

  private

  # Spends `amount` level by level: each level offers [what it takes, what it gives, given per taken].
  def walk(levels, amount)
    left = amount
    got = 0.0
    levels.each do |level|
      takes, gives, per = yield(*level)
      used = [ left, takes ].min
      got += used == takes ? gives : used * per
      left -= used
      return got if left <= 0
    end
    nil
  end

  def convert(levels) = levels.map { |price, size| [ price.to_f * rate, size.to_f ] }
end
