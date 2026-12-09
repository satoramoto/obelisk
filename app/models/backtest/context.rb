# Point-in-time view exposed to strategies during replay. Holds no reference to future events.
class Backtest::Context
  attr_reader :now

  delegate :cash, :position, :average_cost, to: :@broker

  def initialize(broker:)
    @broker = broker
    @now = nil
    @latest_quotes = {}
    @latest_trades = {}
  end

  def latest_quote(market_id) = @latest_quotes[market_id]
  def latest_trade(market_id) = @latest_trades[market_id]

  def buy(market_id, quantity:, limit_price: nil)
    @broker.buy(market_id, quantity: quantity, at: @now, limit_price: limit_price)
  end

  def sell(market_id, quantity:, limit_price: nil)
    @broker.sell(market_id, quantity: quantity, at: @now, limit_price: limit_price)
  end

  def advance_time(time)
    @now = time
  end

  def observe(event)
    @now = event.at
    @latest_quotes[event.market_id] = event if event.kind == :quote
    @latest_trades[event.market_id] = event if event.kind == :trade
    @broker.observe(event)
  end
end
