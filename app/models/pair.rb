# One pair (BTC against USD) across every exchange we watch it on: the market view's aggregated
# top of book and book. Prices in different quote currencies (USD, USDT, USDC) are different pairs.
class Pair
  # One level of the aggregated book: a price, the size there across exchanges, and each one's part.
  Level = Data.define(:price, :size, :venues)

  attr_reader :base, :quote

  # Every pair we watch on at least one exchange, by base then quote; one statement.
  def self.watched = Market.distinct.order(:base, :quote).pluck(:base, :quote).map { |base, quote| new(base, quote) }

  def initialize(base, quote)
    @base = base.upcase
    @quote = quote.upcase
  end

  # The pair as the market view spells it: BTC-USD.
  def symbol = "#{base}-#{quote}"

  def markets = Market.trading(base, quote)

  # Each exchange's ticker, read once, with its market.
  def tickers = @tickers ||= Ticker.joins(:market).merge(markets).includes(:market).order("markets.exchange").to_a

  # The best bid across exchanges, and whose it is: [price, exchange], or nil.
  def best_bid = tickers.select(&:bid).max_by(&:bid)&.then { |ticker| [ ticker.bid, ticker.market.exchange ] }
  def best_ask = tickers.select(&:ask).min_by(&:ask)&.then { |ticker| [ ticker.ask, ticker.market.exchange ] }

  # The last trade price the exchanges' tickers said most recently; nil before any has.
  def last = tickers.select(&:last).max_by(&:observed_at)&.last

  # Every exchange's book for this pair, or only `exchanges`' (by name), merged level by level, best
  # first: { bids: [Level], asks: [Level] }.
  def book(levels: 20, exchanges: nil)
    chosen = exchanges ? snapshots.select { |snapshot| exchanges.include?(snapshot.market.exchange) } : snapshots
    { bids: merge(chosen, :bids, levels, descending: true), asks: merge(chosen, :asks, levels, descending: false) }
  end

  private

  def snapshots = @snapshots ||= BookSnapshot.joins(:market).merge(markets).includes(:market).to_a

  def merge(snapshots, side, levels, descending:)
    by_price = venues_by_price(snapshots, side)
    prices = by_price.keys.sort
    prices.reverse! if descending
    prices.first(levels).map do |price|
      Level.new(price: price, size: by_price[price].values.sum, venues: by_price[price])
    end
  end

  # { price => { exchange => size } } for one side of each exchange's book.
  def venues_by_price(snapshots, side)
    snapshots.each_with_object(Hash.new { |hash, price| hash[price] = {} }) do |snapshot, by_price|
      snapshot.public_send(side).each { |price, size| by_price[price][snapshot.market.exchange] = size }
    end
  end
end
