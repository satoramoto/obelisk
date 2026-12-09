# Point-in-time momentum crossover strategy on trade prices.
# Buys when lookback return >= entry_return_pct and exits when lookback return <= exit_return_pct.
class Backtest::Strategies::Momentum < Backtest::Strategy
  DEFAULT_LOOKBACK = 5
  DEFAULT_ENTRY_PCT = 0.5
  DEFAULT_EXIT_PCT = -0.2
  DEFAULT_ORDER_SIZE = BigDecimal("1")

  def initialize(params = {})
    super
    @lookback = param(:lookback, DEFAULT_LOOKBACK).to_i
    @entry_pct = param(:entry_return_pct, DEFAULT_ENTRY_PCT).to_f
    @exit_pct = param(:exit_return_pct, DEFAULT_EXIT_PCT).to_f
    @order_size = BigDecimal(param(:order_size, DEFAULT_ORDER_SIZE).to_s)
    @windows = Hash.new { |hash, key| hash[key] = [] }
  end

  def on_trade(trade, context)
    window = push_price(trade.market_id, trade.price)
    return if window.size <= @lookback || window.first.zero?

    return_pct = ((trade.price - window.first) / window.first * 100).to_f
    evaluate(trade.market_id, return_pct, context)
  end

  private

  def param(key, default) = params.fetch(key, default)

  def push_price(market_id, price)
    window = @windows[market_id]
    window << price
    window.shift while window.size > @lookback + 1
    window
  end

  def evaluate(market_id, return_pct, context)
    position = context.position(market_id)
    if position.zero? && return_pct >= @entry_pct
      context.buy(market_id, quantity: @order_size)
    elsif position.positive? && return_pct <= @exit_pct
      context.sell(market_id, quantity: position)
    end
  end
end
