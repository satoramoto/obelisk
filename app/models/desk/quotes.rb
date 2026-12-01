# Every watched pair's last price, its change over the last 24 hours and a line of its recent closes,
# for the strip and the watchlist. Three statements, however many pairs.
#
# The change is **ours**: the last price against the pair's first candle in the last 24 hours, so a
# feed that has run for less than a day shows the change since it started. The exchanges' own 24h
# change is not saved yet.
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

  # Every pair's tickers, one statement.
  def lasts
    @lasts ||= Ticker.joins(:market).merge(Market.where(base: @pairs.map(&:base))).includes(:market)
                     .where.not(last: nil).order(:observed_at).to_a
                     .to_h { |ticker| [ ticker.market.pair.symbol, ticker.last ] }
  end

  def quote(pair)
    hours = @hours[pair.symbol]
    last = lasts[pair.symbol] || hours.last&.close
    return unless last

    Quote.new(symbol: pair.symbol, name: NAMES.fetch(pair.base, pair.base), last: last,
              change: change(last, hours.first&.open || last), spark: spark(pair, hours))
  end

  def change(last, opened) = (last - opened) / opened * 100

  def spark(pair, hours)
    closes = hours.map(&:close)
    closes = @minutes[pair.symbol].map(&:close) if closes.size < 2
    closes
  end
end
