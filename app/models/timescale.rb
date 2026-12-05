# What TimescaleDB does for Obelisk on PostgreSQL (docs/timescale.md): trades and quotes as hypertables
# cut into chunks, each chunk compressed once it is older than HOT, every trade kept and quotes dropped
# after RAW_RETENTION, and the continuous aggregates the signals read (TradeBar, PairQuote, PairSpread).
#
# None of this is in db/schema.rb, which stays the one both stores load. `setup!` puts it in place and
# is idempotent: the migration calls it, so does every schema load on PostgreSQL (config/initializers/
# timescale.rb), and `bin/rails timescale:setup` applies it again after a setting below changes.
module Timescale
  # How much time each chunk of quotes holds. Compression works a chunk at a time, so a chunk can only
  # be compressed once all of it is older than HOT: short chunks keep the hot set near HOT, at the cost
  # of more chunks to plan over and fewer rows in each to compress together.
  CHUNK = ENV.fetch("OBELISK_CHUNK", "5 minutes")
  # How much time each chunk of trades holds. Trades are kept for good, back to each market's first
  # (TradeHistory, docs/history.md): years of 5-minute chunks would be over a million, which Timescale
  # plans over badly, so a trade chunk is a day. Chunks made before this setting keep their size.
  TRADE_CHUNK = ENV.fetch("OBELISK_TRADE_CHUNK", "1 day")
  # Raw rows younger than this stay uncompressed, as written.
  HOT = ENV.fetch("OBELISK_HOT", "5 minutes")
  # Quotes older than this are dropped, a chunk at a time. Trades are never dropped. The aggregates
  # keep their own.
  RAW_RETENTION = ENV.fetch("OBELISK_RAW_RETENTION", "7 days")
  # A trade whose price × size is at least this, in the quote currency, is large (the Desk's ≥ $50k).
  LARGE = 50_000

  Hypertable = Data.define(:time, :chunk, :retention)

  # Each hypertable: the column it is cut by, how much time a chunk holds, and when rows are dropped
  # (nil: never).
  HYPERTABLES = {
    "trades" => Hypertable.new("traded_at", TRADE_CHUNK, nil),
    "quotes" => Hypertable.new("sampled_at", CHUNK, RAW_RETENTION)
  }.freeze

  Aggregate = Data.define(:name, :sql, :refresh, :keep)

  # Bars at three sizes, each from the one under it (hierarchical continuous aggregates), one row a
  # market a bucket. VWAP is notional / volume. Buy and sell volume are by the side each exchange
  # reports (docs/feeds.md says whose side that is).
  BARS_1S = <<~SQL.freeze
    SELECT time_bucket('1 second', traded_at) AS bucket, market_id,
           first(price, traded_at) AS open, max(price) AS high, min(price) AS low, last(price, traded_at) AS close,
           sum(size) AS volume, sum(price * size) AS notional,
           coalesce(sum(size) FILTER (WHERE side = 'buy'), 0) AS buy_volume,
           coalesce(sum(size) FILTER (WHERE side = 'sell'), 0) AS sell_volume,
           count(*) AS trades,
           count(*) FILTER (WHERE price * size >= #{LARGE}) AS large_trades,
           coalesce(sum(price * size) FILTER (WHERE price * size >= #{LARGE}), 0) AS large_notional
    FROM trades GROUP BY 1, market_id
  SQL

  def self.rollup(from, size) = <<~SQL
    SELECT time_bucket('#{size}', bucket) AS bucket, market_id,
           first(open, bucket) AS open, max(high) AS high, min(low) AS low, last(close, bucket) AS close,
           sum(volume) AS volume, sum(notional) AS notional, sum(buy_volume) AS buy_volume,
           sum(sell_volume) AS sell_volume, sum(trades)::bigint AS trades, sum(large_trades)::bigint AS large_trades,
           sum(large_notional) AS large_notional
    FROM #{from} GROUP BY 1, market_id
  SQL

  # Each second, the best bid and best ask across a pair's exchanges and whose they are.
  PAIR_QUOTES_1S = <<~SQL.freeze
    SELECT time_bucket('1 second', quotes.sampled_at) AS bucket, markets.base, markets.quote,
           max(quotes.bid) AS best_bid, last(markets.exchange, quotes.bid) AS bid_exchange,
           min(quotes.ask) AS best_ask, first(markets.exchange, quotes.ask) AS ask_exchange,
           count(*) AS venues
    FROM quotes JOIN markets ON markets.id = quotes.market_id
    GROUP BY 1, markets.base, markets.quote
  SQL

  # Each minute, how often and how far a pair's exchanges were crossed: one's best bid above another's
  # best ask. The edge is (best bid − best ask) / best ask in basis points, before fees.
  PAIR_SPREADS_1M = <<~SQL.freeze
    SELECT time_bucket('1 minute', bucket) AS bucket, base, quote,
           count(*) AS seconds,
           count(*) FILTER (WHERE best_bid > best_ask) AS crossed_seconds,
           max((best_bid - best_ask) / best_ask * 10000) AS max_edge_bps,
           avg((best_bid - best_ask) / best_ask * 10000) AS mean_edge_bps
    FROM pair_quotes_1s WHERE venues > 1 GROUP BY 1, base, quote
  SQL

  # In the order they are built; `refresh` is [start offset, end offset, every], `keep` how long the
  # aggregate keeps its rows (nil: always). Between the latest refresh and now, a read takes the raw
  # rows instead (real-time aggregation), so the newest second is always there.
  AGGREGATES = [
    Aggregate.new("trade_bars_1s", BARS_1S, [ "10 minutes", "2 seconds", "30 seconds" ], "2 days"),
    Aggregate.new("trade_bars_1m", rollup("trade_bars_1s", "1 minute"), [ "1 hour", "1 minute", "1 minute" ],
                  "90 days"),
    Aggregate.new("trade_bars_1h", rollup("trade_bars_1m", "1 hour"), [ "1 day", "1 hour", "15 minutes" ], nil),
    Aggregate.new("pair_quotes_1s", PAIR_QUOTES_1S, [ "10 minutes", "2 seconds", "30 seconds" ], "2 days"),
    Aggregate.new("pair_spreads_1m", PAIR_SPREADS_1M, [ "1 hour", "1 minute", "1 minute" ], "90 days")
  ].freeze

  module_function

  def postgres?(connection) = connection.adapter_name == "PostgreSQL"

  # Whether the app's own database is PostgreSQL, and so has all of the above. Reads no connection.
  def enabled? = ActiveRecord::Base.connection_db_config.adapter == "postgresql"

  # Puts everything in place and brings every policy to the settings above. `jobs: false` leaves the
  # background jobs paused (tests, whose rows are never committed for a job to see).
  def setup!(connection, jobs: !Rails.env.test?)
    connection.execute("CREATE EXTENSION IF NOT EXISTS timescaledb")
    HYPERTABLES.each { |table, hypertable| hypertable!(connection, table, hypertable) }
    AGGREGATES.each { |aggregate| aggregate!(connection, aggregate) }
    connection.execute(<<~SQL)
      SELECT alter_job(job_id, scheduled => #{jobs}) FROM timescaledb_information.jobs WHERE job_id >= 1000
    SQL
  end

  # Works out the trade bars from `from` on now, smallest first, as each size is rolled up from the one
  # under it. The refresh policies look back minutes to a day, so trades saved for an older time
  # (Backfill) are only folded in here. Not inside a transaction: Timescale refuses one.
  def refresh_bars!(from, connection = ActiveRecord::Base.connection)
    start = from.utc.beginning_of_hour.iso8601
    %w[trade_bars_1s trade_bars_1m trade_bars_1h].each do |view|
      connection.execute("CALL refresh_continuous_aggregate('#{view}', '#{start}'::timestamptz, NULL)")
    end
  end

  # Lines for `bin/rails timescale:status`: each hypertable's chunks and compression, then each job.
  def status(connection = ActiveRecord::Base.connection)
    tables = HYPERTABLES.keys.map do |table|
      row = connection.select_one(<<~SQL)
        SELECT (SELECT count(*) FROM show_chunks('#{table}')) AS total_chunks,
               coalesce(stats.number_compressed_chunks, 0) AS compressed,
               pg_size_pretty(stats.before_compression_total_bytes) AS before,
               pg_size_pretty(stats.after_compression_total_bytes) AS after,
               pg_size_pretty(hypertable_size('#{table}')) AS size
        FROM (SELECT 1) AS one LEFT JOIN hypertable_compression_stats('#{table}') AS stats ON true
      SQL
      "#{table}: #{row["total_chunks"]} chunks, #{row["compressed"]} compressed " \
        "(#{row["before"] || "0 bytes"} → #{row["after"] || "0 bytes"}), #{row["size"]} in all"
    end
    jobs = connection.select_all(<<~SQL).map { |job| "  #{job.values.join("  ")}" }
      SELECT j.job_id, j.proc_name, coalesce(c.view_name, j.hypertable_name, '') AS target, j.schedule_interval::text,
             coalesce(s.last_run_status, 'not run') AS last_run, s.last_run_started_at
      FROM timescaledb_information.jobs j LEFT JOIN timescaledb_information.job_stats s USING (job_id)
             LEFT JOIN timescaledb_information.continuous_aggregates c ON c.materialization_hypertable_name = j.hypertable_name
      WHERE j.job_id >= 1000 ORDER BY j.job_id
    SQL
    [ *tables, "jobs:", *jobs ]
  end

  def hypertable!(connection, table, hypertable)
    time = hypertable.time
    chunk = interval(hypertable.chunk)
    # A hypertable's unique constraints must name its time column; trades' id was the only one that did not.
    connection.execute("ALTER TABLE #{table} DROP CONSTRAINT IF EXISTS #{table}_pkey")
    timestamptz!(connection, table, time)
    connection.execute(<<~SQL)
      SELECT create_hypertable('#{table}', by_range('#{time}', #{chunk}), if_not_exists => true,
                               migrate_data => true, create_default_indexes => false)
    SQL
    connection.execute("SELECT set_chunk_time_interval('#{table}', #{chunk})")
    compression!(connection, table, time)
    policy!(connection, table, "compression",
            "compress_after => #{interval(HOT)}, schedule_interval => INTERVAL '1 minute'")
    policy!(connection, table, "retention", hypertable.retention && "drop_after => #{interval(hypertable.retention)}")
  end

  # Rails makes a datetime a timestamp without time zone, which it fills with UTC. Timescale's policies
  # measure age against now(), so the time column says it is UTC and the hot window holds in any zone.
  def timestamptz!(connection, table, time)
    return unless column_type(connection, table, time) == "timestamp without time zone"

    connection.execute("ALTER TABLE #{table} ALTER COLUMN #{time} TYPE timestamptz USING #{time} AT TIME ZONE 'UTC'")
  end

  # Compressed a market at a time, newest first within it. Set once: chunks already compressed keep it.
  def compression!(connection, table, time)
    return if compressed?(connection, table)

    connection.execute(<<~SQL)
      ALTER TABLE #{table} SET (timescaledb.compress, timescaledb.compress_segmentby = 'market_id',
                                timescaledb.compress_orderby = '#{time} DESC')
    SQL
  end

  def aggregate!(connection, aggregate)
    connection.execute(<<~SQL)
      CREATE MATERIALIZED VIEW IF NOT EXISTS #{aggregate.name}
      WITH (timescaledb.continuous, timescaledb.materialized_only = false) AS
      #{aggregate.sql} WITH NO DATA
    SQL
    start, finish, every = aggregate.refresh.map { |value| interval(value) }
    policy!(connection, aggregate.name, "continuous_aggregate",
            "start_offset => #{start}, end_offset => #{finish}, schedule_interval => #{every}")
    policy!(connection, aggregate.name, "retention", aggregate.keep && "drop_after => #{interval(aggregate.keep)}")
  end

  # Replaces `table`'s policy of one kind (compression, retention, continuous_aggregate) with one made
  # with `arguments`, or with none when they are nil.
  def policy!(connection, table, kind, arguments)
    connection.execute("SELECT remove_#{kind}_policy('#{table}', if_exists => true)")
    connection.execute("SELECT add_#{kind}_policy('#{table}', #{arguments})") if arguments
  end

  def column_type(connection, table, column)
    connection.select_value(<<~SQL)
      SELECT data_type FROM information_schema.columns
      WHERE table_schema = current_schema() AND table_name = '#{table}' AND column_name = '#{column}'
    SQL
  end

  def compressed?(connection, table)
    connection.select_value(<<~SQL)
      SELECT compression_enabled FROM timescaledb_information.hypertables WHERE hypertable_name = '#{table}'
    SQL
  end

  # A setting as SQL: "5 minutes" is INTERVAL '5 minutes'. Anything else is refused, as the settings come from ENV.
  def interval(value)
    unless value.match?(/\A\d+ (second|minute|hour|day|week)s?\z/)
      raise ArgumentError,
            "not an interval: #{value.inspect}"
    end

    "INTERVAL '#{value}'"
  end
end
