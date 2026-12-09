# Prediction market threshold strategy: buys YES when ask drops below buy_below,
# holds to binary resolution or exits early if bid rises above take_profit_above.
class Backtest::Strategies::PredictionThreshold < Backtest::Strategy
  DEFAULT_BUY_BELOW = BigDecimal("0.40")
  DEFAULT_TAKE_PROFIT = BigDecimal("0.85")
  DEFAULT_ORDER_SIZE = BigDecimal("10")

  def initialize(params = {})
    super
    @buy_below = BigDecimal((self.params[:buy_below] || DEFAULT_BUY_BELOW).to_s)
    tp = self.params.key?(:take_profit_above) ? self.params[:take_profit_above] : DEFAULT_TAKE_PROFIT
    @take_profit = tp.nil? ? nil : BigDecimal(tp.to_s)
    @order_size = BigDecimal((self.params[:order_size] || DEFAULT_ORDER_SIZE).to_s)
    @resolved = {}
  end

  def on_quote(quote, context)
    return if @resolved[quote.market_id]

    position = context.position(quote.market_id)
    if position.zero? && quote.ask <= @buy_below
      context.buy(quote.market_id, quantity: @order_size, limit_price: @buy_below)
    elsif position.positive? && @take_profit && quote.bid >= @take_profit
      context.sell(quote.market_id, quantity: position, limit_price: @take_profit)
    end
  end

  def on_resolution(resolution, _context)
    @resolved[resolution.market_id] = true
  end
end
