# Pricing, slippage, venue fees, and mark-to-market equity snapshots for Backtest::Broker.
module Backtest::Broker::Pricing
  ZERO = BigDecimal("0")
  BPS_DIVISOR = BigDecimal("10000")
  DEFAULT_EQUITY_INTERVAL = 3600

  def equity_points = @equity_points_by_at.values

  def snapshot!(at)
    pos_val = mark_positions_value
    equity = @cash + pos_val
    @peak_equity = equity if equity > @peak_equity
    dd = @peak_equity.positive? ? ((@peak_equity - equity) / @peak_equity * 100).to_f : 0.0
    @last_snapshot_at = at
    @equity_points_by_at[at] = Backtest::Broker::EquityPointRecord.new(at, @cash, pos_val, equity, dd)
  end

  def maybe_snapshot!(at)
    interval = @options.fetch(:equity_interval, DEFAULT_EQUITY_INTERVAL)
    return if interval == :per_trade
    return if @last_snapshot_at && (at - @last_snapshot_at) < interval

    snapshot!(at)
  end

  private

  def execution_price(market_id, side)
    base = base_price(market_id, side)
    return nil unless base

    factor = @slippage_bps / BPS_DIVISOR
    side == :buy ? base * (1 + factor) : base * (1 - factor)
  end

  def base_price(market_id, side)
    quote = @quotes[market_id]
    return side == :buy ? quote.ask : quote.bid if quote

    @last_prices[market_id]
  end

  def compute_fee(market_id, notional)
    notional * fee_bps_for(market_id) / BPS_DIVISOR
  end

  def fee_bps_for(market_id)
    return BigDecimal(@options[:fee_bps].to_s) unless @options[:fee_bps].nil?

    exchange = @markets[market_id]&.exchange
    venue_fee = exchange ? @fees[exchange] : nil
    venue_fee ? BigDecimal(venue_fee.to_s) : ZERO
  end

  def mark_positions_value
    @positions.sum(ZERO) { |market_id, qty| qty * mark_price(market_id) }
  end

  def mark_price(market_id)
    quote = @quotes[market_id]
    return (quote.bid + quote.ask) / 2 if quote

    @last_prices[market_id] || @avg_costs[market_id]
  end
end
