# What a trading bot reads about one pair over the last `window` seconds, from the one-second bars and
# the cross-exchange quotes TimescaleDB keeps (docs/timescale.md). Every figure is ours, worked out from
# the exchanges' trades and tickers. PostgreSQL only. Two statements.
#
# - vwap: notional / volume. A venue's premium is its VWAP against the pair's, in basis points.
# - imbalance: (buy − sell) / (buy + sell) volume, by the side each exchange reports; 1 is all buys.
# - volatility_bps: realized volatility over the window, √Σr² of the one-second log returns of the
#   VWAP (seconds with no trade are skipped), in basis points. Not annualized.
# - large trades: those whose price × size is at least Timescale::LARGE.
# - cross: the latest second's best bid and best ask across exchanges (PairQuote), if within FRESH.
class Signals
  FRESH = 5.seconds
  WINDOWS = 1..3600

  Venue = Data.define(:exchange, :trades, :volume, :vwap, :premium_bps, :imbalance, :volatility_bps)
  Row = Data.define(:exchange, :bucket, :volume, :notional, :buy_volume, :sell_volume, :trades, :large_trades,
                    :large_notional)
  COLUMNS = Row.members.drop(1).map { |column| "trade_bars_1s.#{column}" }.freeze

  attr_reader :pair, :window, :from, :to

  def initialize(pair, window: 60, now: Time.current)
    @pair = pair
    @window = window.to_i.clamp(WINDOWS)
    @to = now
    @from = now - @window
  end

  def trades = rows.sum(&:trades)
  def volume = rows.sum(&:volume)
  def vwap = self.class.vwap(rows)
  def imbalance = self.class.imbalance(rows)
  def large_trades = rows.sum(&:large_trades)
  def large_notional = rows.sum(&:large_notional)
  def volatility_bps = self.class.volatility_bps(rows)

  # Each exchange that traded the pair in the window, by volume, most first.
  def venues
    @venues ||= rows.group_by(&:exchange).map { |exchange, own| venue(exchange, own) }.sort_by { |venue| -venue.volume }
  end

  def cross = @cross ||= PairQuote.of(pair).where(bucket: (to - FRESH)..).newest_first.first

  def self.vwap(rows)
    volume = rows.sum(&:volume)
    volume.positive? ? rows.sum(&:notional) / volume : nil
  end

  def self.imbalance(rows)
    buys = rows.sum(&:buy_volume)
    total = buys + rows.sum(&:sell_volume)
    total.positive? ? (buys - (total - buys)) / total : nil
  end

  def self.volatility_bps(rows)
    prices = rows.group_by(&:bucket).sort.filter_map { |_, second| vwap(second) }
    return nil if prices.size < 2

    Math.sqrt(prices.each_cons(2).sum { |before, after| Math.log(after / before)**2 }) * 10_000
  end

  private

  def venue(exchange, own)
    venue_vwap = self.class.vwap(own)
    Venue.new(exchange: exchange, trades: own.sum(&:trades), volume: own.sum(&:volume), vwap: venue_vwap,
              premium_bps: venue_vwap && vwap ? (venue_vwap - vwap) / vwap * 10_000 : nil,
              imbalance: self.class.imbalance(own), volatility_bps: self.class.volatility_bps(own))
  end

  def rows
    @rows ||= TradeBar::Second.of(pair.markets).where(bucket: from..to).joins(:market)
                              .pluck("markets.exchange", *COLUMNS).map { |values| Row.new(*values) }
  end
end
