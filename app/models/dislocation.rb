# A time one exchange's bid for a coin stood above another's ask for at least OPEN_SIZE dollars,
# walked through both books before fees (Arbitrage::Ladder): when it opened and closed, its widest gross
# edge and the largest of Arbitrage::Ladder::SIZES still crossed then. The feeds' writer tracks them
# once a second (`track!`); the gap log reads them. Ours, from the books the feeds saved.
class Dislocation < ApplicationRecord
  OPEN_SIZE = Arbitrage::Ladder::SIZES.first

  scope :open, -> { where(closed_at: nil) }
  scope :of, ->(base) { where(base: base.upcase) }
  scope :since, ->(time) { where(opened_at: time..) }
  scope :newest_first, -> { order(opened_at: :desc, id: :desc) }

  # A route crossed now: its gross edge at OPEN_SIZE, and the largest size still crossed.
  Crossing = Data.define(:base, :buy_exchange, :sell_exchange, :bps, :size, :at) do
    def key = [ base, buy_exchange, sell_exchange ]

    def to_row
      { base: base, buy_exchange: buy_exchange, sell_exchange: sell_exchange, opened_at: at, last_seen_at: at,
        peak_bps: bps, peak_at: at, peak_size: size, created_at: at, updated_at: at }
    end
  end

  # Opens a dislocation for each route crossed now, widens the open ones still crossed, and closes those
  # that are not. One read of the open ones, one of each coin's books, one write for the open ones and
  # one for the new.
  def self.track!(bases: Arbitrage.bases, fees: Arbitrage::Fees.configured, now: Time.current)
    crossed = crossed_now(bases, fees, now)
    held = open.index_by(&:key)
    upsert_all(held.map { |key, row| row.following(crossed[key], now) }, unique_by: :id) if held.any?
    fresh = crossed.except(*held.keys).values
    insert_all(fresh.map(&:to_row)) if fresh.any?
  end

  # { key => Crossing } for every coin.
  def self.crossed_now(bases, fees, now)
    bases.flat_map { |base| crossings(Arbitrage::Ladder.new(base, fees: fees, now: now)) }.index_by(&:key)
  end

  # Every route of `ladder` crossed at OPEN_SIZE, with the largest size it is still crossed at.
  def self.crossings(ladder)
    crossed = Arbitrage::Ladder::SIZES.index_with { |size| crossed_routes(ladder, size) }
    crossed.fetch(OPEN_SIZE).map do |route|
      Crossing.new(base: ladder.base, buy_exchange: route.buy, sell_exchange: route.sell, bps: route.gross_bps,
                   size: deepest(crossed, route), at: ladder.at)
    end
  end

  # The largest size `route` is crossed at, of { size => crossed routes }.
  def self.deepest(crossed, route)
    crossed.keys.reverse.find { |size| crossed[size].any? { |at| [ at.buy, at.sell ] == [ route.buy, route.sell ] } }
  end

  def self.crossed_routes(ladder, size) = ladder.routes(size).select { |route| route.gross_bps.positive? }

  def key = [ base, buy_exchange, sell_exchange ]

  def open? = closed_at.nil?

  # This row a second on: still open and widened to `crossing` if it is wider, or closed when nothing
  # crosses now.
  def following(crossing, now)
    row = attributes.symbolize_keys.merge(updated_at: now)
    return row.merge(closed_at: now) unless crossing

    row = row.merge(last_seen_at: now)
    crossing.bps > peak_bps ? row.merge(peak_bps: crossing.bps, peak_at: now, peak_size: crossing.size) : row
  end

  # How long it lasted, or has lasted so far, in seconds.
  def seconds(now = Time.current) = ((closed_at || now) - opened_at).to_f

  # The widest edge after both legs' fees (Arbitrage::Fees); nil when either fee is not known.
  def peak_net_bps(fees = Arbitrage::Fees.configured)
    fee = fees.round_trip(buy_exchange, sell_exchange)
    fee && (peak_bps - fee)
  end
end
