# Simulated execution broker using exact BigDecimal math for cash, positions, fees, slippage, and settlements.
class Backtest::Broker
  include Backtest::Broker::Pricing

  FillRecord = Data.define(:market_id, :side, :price, :quantity, :fee, :slippage_bps, :realized_pnl, :executed_at)
  EquityPointRecord = Data.define(:at, :cash, :positions_value, :equity, :drawdown_pct)

  attr_reader :cash, :trades

  def initialize(initial_cash:, markets: {}, options: {})
    @cash = BigDecimal(initial_cash.to_s)
    @markets = markets
    @options = options.to_h.transform_keys(&:to_sym)
    @slippage_bps = BigDecimal((@options[:slippage_bps] || 0).to_s)
    @fees = @options[:fees] || Arbitrage::Fees.configured
    init_books
  end

  def position(market_id) = @positions[market_id]
  def average_cost(market_id) = @avg_costs[market_id]

  def observe(event)
    @quotes[event.market_id] = event if event.kind == :quote
    @last_prices[event.market_id] = event.price if event.kind == :trade
  end

  def buy(market_id, quantity:, at:, limit_price: nil)
    qty = BigDecimal(quantity.to_s)
    price = execution_price(market_id, :buy)
    return nil unless valid_buy?(qty, price, limit_price)

    fee = compute_fee(market_id, price * qty)
    return nil if (price * qty) + fee > @cash

    apply_buy(FillRecord.new(market_id, "buy", price, qty, fee, @slippage_bps.to_f, nil, at))
  end

  def sell(market_id, quantity:, at:, limit_price: nil)
    qty = BigDecimal(quantity.to_s)
    price = execution_price(market_id, :sell)
    return nil unless valid_sell?(market_id, qty, price, limit_price)

    fee = compute_fee(market_id, price * qty)
    realized = ((price * qty) - fee) - (qty * @avg_costs[market_id])
    apply_sell(FillRecord.new(market_id, "sell", price, qty, fee, @slippage_bps.to_f, realized, at))
  end

  def settle(market_id, settlement_price:, at:)
    qty = @positions[market_id]
    return nil unless qty.positive?

    price = BigDecimal(settlement_price.to_s)
    realized = (price * qty) - (qty * @avg_costs[market_id])
    @cash += price * qty
    clear_position(market_id)
    record_fill(FillRecord.new(market_id, "settle", price, qty, ZERO, 0.0, realized, at))
  end

  private

  def init_books
    @positions = Hash.new(ZERO)
    @avg_costs = Hash.new(ZERO)
    @quotes = {}
    @last_prices = {}
    @trades = []
    @equity_points_by_at = {}
    @peak_equity = @cash
    @last_snapshot_at = nil
  end

  def valid_buy?(qty, fill_price, limit_price)
    return false unless qty.positive? && fill_price&.positive?

    limit_price.nil? || fill_price <= BigDecimal(limit_price.to_s)
  end

  def valid_sell?(market_id, qty, fill_price, limit_price)
    return false unless qty.positive? && fill_price && qty <= @positions[market_id]

    limit_price.nil? || fill_price >= BigDecimal(limit_price.to_s)
  end

  def apply_buy(fill)
    cost = (fill.price * fill.quantity) + fill.fee
    add_position(fill.market_id, fill.quantity, cost)
    @cash -= cost
    record_fill(fill)
  end

  def add_position(market_id, qty, cost)
    prev_qty = @positions[market_id]
    new_qty = prev_qty + qty
    @avg_costs[market_id] = ((prev_qty * @avg_costs[market_id]) + cost) / new_qty
    @positions[market_id] = new_qty
  end

  def apply_sell(fill)
    @cash += (fill.price * fill.quantity) - fill.fee
    remaining = @positions[fill.market_id] - fill.quantity
    remaining.positive? ? @positions[fill.market_id] = remaining : clear_position(fill.market_id)
    record_fill(fill)
  end

  def clear_position(market_id)
    @positions.delete(market_id)
    @avg_costs.delete(market_id)
  end

  def record_fill(fill)
    @trades << fill
    snapshot!(fill.executed_at) if @options[:equity_interval] == :per_trade
    fill
  end
end
