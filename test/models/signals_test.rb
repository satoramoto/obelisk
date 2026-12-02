require "test_helper"

class SignalsTest < ActiveSupport::TestCase
  NOW = Time.utc(2026, 12, 1, 18, 30)
  COINBASE = %w[coinbase BTC-USD].freeze
  KRAKEN = %w[kraken BTC/USD].freeze

  setup do
    skip "TimescaleDB runs on PostgreSQL only" unless Timescale.enabled?
    @ids = watch([ Exchange::Coinbase.new(%w[BTC-USD]), Exchange::Kraken.new(%w[BTC/USD]) ])
  end

  def print(key, ago, (price, size, side))
    Print.new(key: key, at: NOW - ago, price: price, size: size, side: side, trade_id: "#{key.first}-#{ago}")
  end

  test "price, flow, volatility and each venue's premium over the window" do
    Trade.record!([ print(COINBASE, 30, [ 100.0, 3.0, "buy" ]), print(COINBASE, 20, [ 101.0, 1.0, "sell" ]),
                    print(KRAKEN, 10, [ 102.0, 1.0, "buy" ]), print(KRAKEN, 120, [ 50.0, 9.0, "sell" ]) ], ids: @ids)
    Quote.record!([ Tick.new(key: COINBASE, at: NOW, bid: 100.3, ask: 100.4),
                    Tick.new(key: KRAKEN, at: NOW, bid: 99.9, ask: 100.1) ], sampled_at: NOW - 1, ids: @ids)

    signals = Signals.new(Pair.new("BTC", "USD"), window: 60, now: NOW)

    vwap = (300.0 + 101 + 102) / 5
    assert_equal [ 3, 5.0, 0 ], [ signals.trades, signals.volume, signals.large_trades ]
    assert_in_delta vwap, signals.vwap
    assert_in_delta (4.0 - 1) / 5, signals.imbalance
    assert_in_delta Math.sqrt((Math.log(101.0 / 100)**2) + (Math.log(102.0 / 101)**2)) * 10_000, signals.volatility_bps
    assert_equal %w[coinbase kraken], signals.venues.map(&:exchange)
    assert_in_delta (102.0 - vwap) / vwap * 10_000, signals.venues.last.premium_bps
    assert_in_delta 0.2 / 100.1 * 10_000, signals.cross.edge_bps
  end

  test "a quiet window has no prices and no cross" do
    signals = Signals.new(Pair.new("BTC", "USD"), window: 60, now: NOW)

    assert_equal [ 0, nil, nil, nil, [], nil ],
                 [ signals.trades, signals.vwap, signals.imbalance, signals.volatility_bps, signals.venues,
                   signals.cross ]
  end
end
