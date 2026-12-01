# One pair (BTC against USD) across every exchange we watch it on: the market view's aggregated
# top of book and book. Prices in different quote currencies (USD, USDT, USDC) are different pairs.
class Pair
  # One level of the aggregated book: a price, the size there across exchanges, and each one's part.
  Level = Data.define(:price, :size, :venues)

  attr_reader :base, :quote

  def initialize(base, quote)
    @base = base.upcase
    @quote = quote.upcase
  end

  def markets = Market.trading(base, quote)

  # Each exchange's ticker, read once, with its market.
  def tickers = @tickers ||= Ticker.joins(:market).merge(markets).includes(:market).order("markets.exchange").to_a

  # The best bid across exchanges, and whose it is: [price, exchange], or nil.
  def best_bid = tickers.select(&:bid).max_by(&:bid)&.then { |ticker| [ ticker.bid, ticker.market.exchange ] }
  def best_ask = tickers.select(&:ask).min_by(&:ask)&.then { |ticker| [ ticker.ask, ticker.market.exchange ] }

  # Every exchange's book for this pair, merged level by level, best first: { bids: [Level], asks: [Level] }.
  def book(levels: 20)
    { bids: merge(:bids, levels, descending: true), asks: merge(:asks, levels, descending: false) }
  end

  private

  def snapshots = @snapshots ||= BookSnapshot.joins(:market).merge(markets).includes(:market).to_a

  def merge(side, levels, descending:)
    by_price = venues_by_price(side)
    prices = by_price.keys.sort
    prices.reverse! if descending
    prices.first(levels).map do |price|
      Level.new(price: price, size: by_price[price].values.sum, venues: by_price[price])
    end
  end

  # { price => { exchange => size } } for one side of every exchange's book.
  def venues_by_price(side)
    snapshots.each_with_object(Hash.new { |hash, price| hash[price] = {} }) do |snapshot, by_price|
      snapshot.public_send(side).each { |price, size| by_price[price][snapshot.market.exchange] = size }
    end
  end
end
