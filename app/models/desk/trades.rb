# Recent Trades for one pair: every exchange's trades merged, newest first, as each exchange sent
# them. One statement.
class Desk::Trades
  COUNT = 40

  def initialize(pair)
    @pair = pair
  end

  def rows
    Trade.recent(@pair.markets, COUNT).map do |trade|
      { side: trade.side, price: trade.price, size: trade.size, venue: Parts::VenueTag::CODES.fetch(trade.market.exchange),
        time: trade.traded_at.utc.strftime("%H:%M:%S") }
    end
  end
end
