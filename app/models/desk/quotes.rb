# Every watched pair's last price, its change over the last 24 hours and a line of its recent closes,
# for the strip and the watchlist. Three statements, however many pairs.
#
# The last price and the 24h change are the exchanges' own, from the pair's most recent ticker. Only
# when no ticker has a 24h change is it **ours**: the last price against the pair's first candle in the
# last 24 hours, which for a feed that has run less than a day is the change since it started.
class Desk::Quotes
  Quote = Data.define(:symbol, :name, :last, :change, :spark)

  NAMES = { "BTC" => "Bitcoin", "ETH" => "Ethereum", "SOL" => "Solana", "XRP" => "XRP", "LINK" => "Chainlink",
            "AVAX" => "Avalanche", "DOGE" => "Dogecoin", "ADA" => "Cardano" }.freeze

  def initialize(pairs, now: Time.current)
    @pairs = pairs
    @hours = PairCandles.new(pairs, from: now - 24.hours, to: now, interval: 1.hour.to_i)
    @minutes = PairCandles.new(pairs, from: now - 1.hour, to: now, interval: 60)
  end

  # Quotes for the pairs that have a price yet.
  def all = @all ||= @pairs.filter_map { |pair| quote(pair) }

  def [](symbol) = all.find { |quote| quote.symbol == symbol }

  private

  # Every pair's most recent ticker, one statement.
  def tickers
    @tickers ||= Ticker.joins(:market).merge(Market.where(base: @pairs.map(&:base))).includes(:market)
                       .where.not(last: nil).order(:observed_at).to_a
                       .index_by { |ticker| ticker.market.pair.symbol }
  end

  def quote(pair)
    hours = @hours[pair.symbol]
    ticker = tickers[pair.symbol]
    last = ticker&.last || hours.last&.close
    return unless last

    Quote.new(symbol: pair.symbol, name: NAMES.fetch(pair.base, pair.base), last: last,
              change: change(ticker, last, hours), spark: spark(pair, hours))
  end

  # The exchange's own, or ours: the last price against the first hour's open.
  def change(ticker, last, hours)
    return ticker.change_24h if ticker&.change_24h

    opened = hours.first&.open || last
    (last - opened) / opened * 100
  end

  def spark(pair, hours)
    closes = hours.map(&:close)
    closes = @minutes[pair.symbol].map(&:close) if closes.size < 2
    closes
  end
end
