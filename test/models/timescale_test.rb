require "test_helper"

# TimescaleDB's part, on PostgreSQL (docs/timescale.md). The background jobs are paused in tests and
# nothing is committed, so every aggregate read here is real-time: worked out from the raw rows.
class TimescaleTest < ActiveSupport::TestCase
  NOW = Time.utc(2026, 12, 1, 18, 30)
  COINBASE = %w[coinbase BTC-USD].freeze
  KRAKEN = %w[kraken BTC/USD].freeze

  setup do
    skip "TimescaleDB runs on PostgreSQL only" unless Timescale.enabled?
    @ids = watch([ Exchange::Coinbase.new(%w[BTC-USD]), Exchange::Kraken.new(%w[BTC/USD]) ])
  end

  delegate :connection, to: :'ActiveRecord::Base'

  def print(key, at, (price, size, side, id))
    Print.new(key: key, at: at, price: price, size: size, side: side || "buy",
              trade_id: id || "#{key.first}-#{at.to_f}-#{price}")
  end

  test "quotes are hypertables of five-minute chunks and trades of day-long ones, compressed a market at a time" do
    assert_equal [ %w[quotes sampled_at PT5M market_id], %w[trades traded_at P1D market_id] ],
                 connection.select_rows(<<~SQL)
                   SELECT d.hypertable_name, d.column_name, d.time_interval::text, s.segmentby
                   FROM timescaledb_information.dimensions d
                   JOIN timescaledb_information.hypertable_compression_settings s ON s.hypertable::text = d.hypertable_name
                   WHERE d.hypertable_schema = 'public' ORDER BY 1
                 SQL
  end

  test "raw rows are compressed after five minutes; quotes are dropped after seven days, trades never" do
    jobs = connection.select_rows(<<~SQL)
      SELECT coalesce(c.view_name, j.hypertable_name), j.proc_name,
             coalesce(j.config->>'compress_after', j.config->>'drop_after', j.config->>'start_offset')
      FROM timescaledb_information.jobs j
      LEFT JOIN timescaledb_information.continuous_aggregates c ON c.materialization_hypertable_name = j.hypertable_name
      WHERE j.job_id >= 1000
    SQL

    assert_includes jobs, %w[trades policy_compression PT5M]
    assert_not_includes jobs.map { |job| job[0, 2] }, %w[trades policy_retention]
    assert_includes jobs, %w[quotes policy_compression PT5M]
    assert_includes jobs, %w[quotes policy_retention P7D]
    assert_includes jobs, %w[trade_bars_1s policy_retention P2D]
    assert_includes jobs, %w[trade_bars_1m policy_retention P90D]
    assert_includes jobs, %w[trade_bars_1h policy_refresh_continuous_aggregate P1D]
    assert_not_includes jobs.map { |job| job[0, 2] }, %w[trade_bars_1h policy_retention]
  end

  test "setting up again changes nothing" do
    before = connection.select_rows("SELECT count(*) FROM timescaledb_information.jobs WHERE job_id >= 1000")
    Timescale.setup!(connection, jobs: false)

    assert_equal before,
                 connection.select_rows("SELECT count(*) FROM timescaledb_information.jobs WHERE job_id >= 1000")
  end

  test "a second's bar: open, high, low, close, VWAP, flow and large trades" do
    Trade.record!([ print(COINBASE, NOW + 0.1, [ 100.0, 1.0 ]), print(COINBASE, NOW + 0.5, [ 104.0, 600.0, "sell" ]),
                    print(COINBASE, NOW + 0.9, [ 102.0, 1.0 ]), print(COINBASE, NOW + 1.2, [ 90.0, 1.0 ]) ], ids: @ids)

    bar = TradeBar::Second.of(Market.on("coinbase")).chronological.first
    assert_equal [ NOW, 100.0, 104.0, 100.0, 102.0, 602.0, 3, 1, 62_400.0 ],
                 [ bar.bucket, bar.open, bar.high, bar.low, bar.close, bar.volume, bar.trades, bar.large_trades,
                   bar.large_notional ]
    assert_in_delta (100.0 + (104.0 * 600) + 102.0) / 602, bar.vwap
    assert_in_delta (2.0 - 600) / 602, bar.imbalance
  end

  test "minute and hour bars are rolled up from the seconds" do
    Trade.record!([ print(COINBASE, NOW + 5, [ 100.0, 1.0 ]), print(COINBASE, NOW + 50, [ 110.0, 3.0, "sell" ]),
                    print(COINBASE, NOW + 70, [ 90.0, 1.0 ]) ], ids: @ids)

    minutes = TradeBar::Minute.chronological.map { |bar| [ bar.bucket, bar.open, bar.high, bar.close, bar.volume ] }
    assert_equal [ [ NOW, 100.0, 110.0, 110.0, 4.0 ], [ NOW + 60, 90.0, 90.0, 90.0, 1.0 ] ], minutes
    hour = TradeBar::Hour.sole
    assert_equal [ NOW.beginning_of_hour, 100.0, 110.0, 90.0, 90.0, 3, 2.0, 3.0 ],
                 [ hour.bucket, hour.open, hour.high, hour.low, hour.close, hour.trades, hour.buy_volume,
                   hour.sell_volume ]
  end

  test "a compressed chunk takes a resent trade and still keeps it once" do
    Trade.record!([ print(COINBASE, NOW, [ 100.0, 1.0, "buy", "1" ]) ], ids: @ids)
    connection.execute("SELECT compress_chunk(chunk) FROM show_chunks('trades') AS chunk")
    Trade.record!([ print(COINBASE, NOW, [ 100.5, 1.0, "buy", "1" ]) ], ids: @ids)

    assert_equal [ [ "1", 100.5 ] ], Trade.pluck(:trade_id, :price)
    assert_equal 1,
                 connection.select_value("SELECT number_compressed_chunks FROM hypertable_compression_stats('trades')")
  end

  test "each second's best bid and ask across exchanges, and each minute's crossed seconds" do
    Quote.record!([ Tick.new(key: COINBASE, at: NOW, bid: 100.0, ask: 100.2),
                    Tick.new(key: KRAKEN, at: NOW, bid: 99.9, ask: 100.1) ], sampled_at: NOW, ids: @ids)
    Quote.record!([ Tick.new(key: COINBASE, at: NOW, bid: 100.3, ask: 100.4),
                    Tick.new(key: KRAKEN, at: NOW, bid: 99.9, ask: 100.1) ], sampled_at: NOW + 1, ids: @ids)

    crossed = PairQuote.of(Pair.new("BTC", "USD")).newest_first.first
    assert_equal [ NOW + 1, 100.3, "coinbase", 100.1, "kraken", 2, true ],
                 [ crossed.bucket, crossed.best_bid, crossed.bid_exchange, crossed.best_ask, crossed.ask_exchange,
                   crossed.venues, crossed.crossed? ]
    assert_in_delta 0.2 / 100.1 * 10_000, crossed.edge_bps

    minute = PairSpread.of(Pair.new("BTC", "USD")).sole
    assert_equal [ NOW, 2, 1 ], [ minute.bucket, minute.seconds, minute.crossed_seconds ]
    assert_in_delta 0.2 / 100.1 * 10_000, minute.max_edge_bps
  end
end
