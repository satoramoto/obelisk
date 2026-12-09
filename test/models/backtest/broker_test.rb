require "test_helper"

class Backtest::BrokerTest < ActiveSupport::TestCase
  setup do
    @t0 = Time.utc(2026, 12, 1, 12, 0, 0)
    @gate = Market.create!(exchange: "gate", symbol: "BTC_USDT", base: "BTC", quote: "USDT")
    @coinbase = Market.create!(exchange: "coinbase", symbol: "BTC-USD", base: "BTC", quote: "USD")
  end

  test "uses quote ask/bid, applies slippage and venue fees, and preserves exact decimal PnL" do
    broker = Backtest::Broker.new(
      initial_cash: BigDecimal("10000"),
      markets: { @gate.id => @gate },
      options: { slippage_bps: 10, equity_interval: :per_trade }
    )
    broker.observe(quote_event(@gate.id, @t0, "99", "100"))

    buy = broker.buy(@gate.id, quantity: "2", at: @t0)
    assert_equal BigDecimal("100.1"), buy.price
    assert_equal BigDecimal("0.4004"), buy.fee
    assert_equal BigDecimal("2"), broker.position(@gate.id)

    broker.observe(quote_event(@gate.id, @t0 + 60, "110", "111"))
    sell = broker.sell(@gate.id, quantity: "2", at: @t0 + 60)

    assert_equal BigDecimal("109.89"), sell.price
    assert_equal BigDecimal("0.43956"), sell.fee
    assert_equal BigDecimal("0"), broker.position(@gate.id)
    assert_equal broker.cash - BigDecimal("10000"), sell.realized_pnl
  end

  test "falls back to trade price when no quote observed and enforces limit prices" do
    broker = Backtest::Broker.new(initial_cash: BigDecimal("1000"), markets: { @coinbase.id => @coinbase })
    broker.observe(trade_event(@coinbase.id, @t0, "50"))

    assert_nil broker.buy(@coinbase.id, quantity: "1", at: @t0, limit_price: "49.99")
    fill = broker.buy(@coinbase.id, quantity: "1", at: @t0, limit_price: "50")
    assert_equal BigDecimal("50"), fill.price

    assert_nil broker.sell(@coinbase.id, quantity: "1", at: @t0 + 1, limit_price: "50.01")
    assert_not_nil broker.sell(@coinbase.id, quantity: "1", at: @t0 + 1, limit_price: "50")
  end

  test "settles binary prediction positions at 0 or 1 with zero fee" do
    broker = Backtest::Broker.new(initial_cash: BigDecimal("100"), options: { fee_bps: 10 })
    broker.observe(quote_event(@coinbase.id, @t0, "0.38", "0.40"))
    broker.buy(@coinbase.id, quantity: "100", at: @t0)

    settle = broker.settle(@coinbase.id, settlement_price: "1", at: @t0 + 3600)

    assert_equal "settle", settle.side
    assert_equal BigDecimal("0"), settle.fee
    assert_equal BigDecimal("0"), broker.position(@coinbase.id)
    assert_equal BigDecimal("59.96"), settle.realized_pnl
    assert_equal BigDecimal("159.96"), broker.cash
  end

  test "tracks equity snapshots and peak-to-trough drawdown" do
    broker = Backtest::Broker.new(initial_cash: BigDecimal("1000"), options: { fee_bps: 0 })
    broker.snapshot!(@t0)
    broker.observe(quote_event(@coinbase.id, @t0 + 1, "100", "100"))
    broker.buy(@coinbase.id, quantity: "5", at: @t0 + 1)

    broker.observe(quote_event(@coinbase.id, @t0 + 2, "120", "120"))
    broker.snapshot!(@t0 + 2)
    broker.observe(quote_event(@coinbase.id, @t0 + 3, "80", "80"))
    broker.snapshot!(@t0 + 3)

    points = broker.equity_points
    assert_equal BigDecimal("1100"), points[1].equity
    assert_in_delta 0.0, points[1].drawdown_pct, 1e-6
    assert_equal BigDecimal("900"), points[2].equity
    assert_in_delta(200.0 / 1100.0 * 100.0, points[2].drawdown_pct, 1e-6)
  end

  private

  def quote_event(market_id, at, bid, ask)
    Backtest::Replay::QuoteEvent.new(at, market_id, BigDecimal(bid), nil, BigDecimal(ask), nil)
  end

  def trade_event(market_id, at, price)
    Backtest::Replay::TradeEvent.new(at, market_id, 1, "t1", "buy", BigDecimal(price), BigDecimal("1"))
  end
end
