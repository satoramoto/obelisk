# TimescaleDB

On PostgreSQL (`OBELISK_DATABASE=postgres`, `docs/adr/0001-database.md`) TimescaleDB keeps every trade
and every second's top of book, compresses them once they are a few minutes old, and works out what a
trading bot reads: bars at 1 second, 1 minute and 1 hour with VWAP and buy/sell flow, and how often and
how far the exchanges' prices cross. On SQLite none of this exists: trades and quotes keep their last 15
minutes, and the query API's `signals`, `bars` and `spreads` are empty.

Everything here is `Timescale` (`app/models/timescale.rb`). It is not in `db/schema.rb`, which stays the
one file both stores load; every schema load on PostgreSQL applies it (`config/initializers/timescale.rb`),
and so does the migration.

## What is kept

| Table or view | What | Kept |
| --- | --- | --- |
| `trades` | every trade as the exchange sent it (hypertable on `traded_at`), and each market's history back to its first (`docs/history.md`) | always, in chunks of a day, compressed once the whole chunk is 5 minutes old |
| `quotes` | each market's best bid and ask, sampled once a second from its ticker (hypertable on `sampled_at`) | 7 days, compressed after 5 minutes |
| `trade_bars_1s` | per market per second: open, high, low, close, volume, notional, buy and sell volume, trades, large trades | 2 days |
| `trade_bars_1m` | the same per minute, rolled up from the seconds | 90 days |
| `trade_bars_1h` | the same per hour, rolled up from the minutes | always |
| `pair_quotes_1s` | per pair per second: the best bid and best ask across exchanges, and whose | 2 days |
| `pair_spreads_1m` | per pair per minute: seconds quoted, seconds crossed, widest and mean edge | 90 days |

The views are continuous aggregates: a background job refreshes each one every 30 seconds to 15 minutes,
and a read takes whatever is newer than the last refresh from the rows under it (real-time aggregation),
so the current second is always there. Every figure in them is ours, worked out from the exchanges'
trades and tickers (AGENTS.md, "Data pipelines").

- **VWAP** is notional / volume, where notional is price × size summed.
- **Imbalance** is (buy − sell) / (buy + sell) volume, from −1 (all sells) to 1 (all buys), by the side
  each exchange reports. Kraken and Crypto.com say the taker's side; whose side Coinbase's is has not
  been checked yet (`docs/feeds.md`, "Not yet proved"), so read Coinbase's flow per venue until it is.
- **Large** trades are those whose price × size is at least $50,000, the Desk's "≥ $50k".
- **Crossed** means one exchange's best bid is above another's best ask. The **edge** is
  (best bid − best ask) / best ask in basis points, before fees: positive when crossed, and only worth
  taking when it is wider than both exchanges' taker fees together.

## The hot set

Quotes go into chunks of 5 minutes each. A chunk is compressed (columnar, a market at a time) once all
of it is more than 5 minutes old, so the newest 5 to 10 minutes stay as written and everything older is
compressed. A late or resent trade can still land in a compressed chunk.

Short chunks are the price of a small hot set: 288 chunks a day, about 2,000 a week, for the planner to
rule out on every query (cheap when the query names a time range, as all of ours do), and fewer rows per
market in each chunk to compress together. If compression ratios disappoint or planning grows slow,
longer chunks (`OBELISK_CHUNK=1 hour`) and a longer hot window are the trade.

Trades are kept for good, back to each market's first trade (`docs/history.md`), so their chunks are a
day each: years of 5-minute chunks would be over a million for the planner to rule out. The day being
written stays uncompressed until it is over; every day before it is compressed. Chunks made before the
change keep their 5 minutes.

The settings, read from the environment when the policies are applied:

| Variable | Default | What |
| --- | --- | --- |
| `OBELISK_CHUNK` | `5 minutes` | time in each chunk of `quotes` |
| `OBELISK_TRADE_CHUNK` | `1 day` | time in each chunk of `trades` |
| `OBELISK_HOT` | `5 minutes` | how old a chunk must be before it is compressed |
| `OBELISK_RAW_RETENTION` | `7 days` | when quotes are dropped; trades never are |

Trades older than the refresh policies look back (a backfill, `docs/backfill.md`) are folded into the
bars by `Timescale.refresh_bars!`.

After changing one, `bin/rails timescale:setup` applies it (it is idempotent). A new chunk size applies
to chunks made from then on.

## What a bot reads

The query API (`POST /graphql`) gives a pair's signals over the last `window` seconds in one call:

```graphql
{
  pair(base: "BTC", quote: "USD") {
    signals(window: 60) {
      vwap imbalance volatilityBps largeTrades largeNotional
      venues { exchange vwap premiumBps imbalance volatilityBps }
      cross { bestBid bidExchange bestAsk askExchange edgeBps crossed }
    }
    bars(size: "1s", from: "2026-12-02T01:00:00Z") { exchange time open high low close vwap buyVolume sellVolume }
    spreads(from: "2026-12-02T00:00:00Z") { time seconds crossedSeconds maxEdgeBps meanEdgeBps }
  }
}
```

`volatilityBps` is realized volatility over the window: √Σr² of the one-second VWAP's log returns, in
basis points, not annualized. A venue's `premiumBps` is its VWAP against the pair's across exchanges.

## In psql

    podman exec -it obelisk_postgres_1 psql -U obelisk obelisk_development

Times are UTC. `bin/rails timescale:status` prints the first two below.

How much is compressed, and what it saved:

```sql
SELECT hypertable_name, count(*) AS chunks, count(*) FILTER (WHERE is_compressed) AS compressed,
       min(range_start) AS oldest
FROM timescaledb_information.chunks GROUP BY 1;

SELECT pg_size_pretty(before_compression_total_bytes) AS before,
       pg_size_pretty(after_compression_total_bytes) AS after
FROM hypertable_compression_stats('trades');
```

The background jobs, and whether their last run worked:

```sql
SELECT j.job_id, j.proc_name, coalesce(c.view_name, j.hypertable_name) AS target, s.last_run_status, s.next_start
FROM timescaledb_information.jobs j
LEFT JOIN timescaledb_information.job_stats s USING (job_id)
LEFT JOIN timescaledb_information.continuous_aggregates c ON c.materialization_hypertable_name = j.hypertable_name
WHERE j.job_id >= 1000 ORDER BY 1;
```

The last minute of BTC-USD, second by second, on each exchange:

```sql
SELECT b.bucket, m.exchange, b.close, round((b.notional / b.volume)::numeric, 2) AS vwap, b.volume,
       b.buy_volume, b.sell_volume, b.trades
FROM trade_bars_1s b JOIN markets m ON m.id = b.market_id
WHERE m.base = 'BTC' AND m.quote = 'USD' AND b.bucket > now() - interval '1 minute'
ORDER BY b.bucket DESC, m.exchange;
```

Each exchange's premium over the pair's VWAP, minute by minute, for the last hour. A venue that sits
persistently above the others is where to sell and below is where to buy:

```sql
WITH venue AS (
  SELECT b.bucket, m.base, m.quote, m.exchange, b.notional, b.volume
  FROM trade_bars_1m b JOIN markets m ON m.id = b.market_id
  WHERE b.bucket > now() - interval '1 hour'
), pair AS (
  SELECT bucket, base, quote, sum(notional) / sum(volume) AS vwap FROM venue GROUP BY 1, 2, 3
)
SELECT v.bucket, v.base || '-' || v.quote AS pair, v.exchange,
       round(((v.notional / v.volume - p.vwap) / p.vwap * 10000)::numeric, 1) AS premium_bps
FROM venue v JOIN pair p USING (bucket, base, quote)
ORDER BY v.bucket DESC, pair, premium_bps DESC;
```

Crossed books in the last ten minutes, widest first:

```sql
SELECT bucket, base || '-' || quote AS pair, bid_exchange, best_bid, ask_exchange, best_ask,
       round(((best_bid - best_ask) / best_ask * 10000)::numeric, 1) AS edge_bps
FROM pair_quotes_1s
WHERE best_bid > best_ask AND bucket > now() - interval '10 minutes'
ORDER BY edge_bps DESC LIMIT 20;
```

How often each pair crossed, and by how much, per hour today:

```sql
SELECT time_bucket('1 hour', bucket) AS hour, base || '-' || quote AS pair, sum(seconds) AS seconds,
       sum(crossed_seconds) AS crossed, round(max(max_edge_bps)::numeric, 1) AS widest_bps
FROM pair_spreads_1m WHERE bucket > date_trunc('day', now())
GROUP BY 1, 2 ORDER BY 1 DESC, crossed DESC;
```

Buy/sell flow over rolling five minutes, from the minute bars (5-minute bars are a `time_bucket` away):

```sql
SELECT time_bucket('5 minutes', b.bucket) AS bucket, m.exchange,
       round(((sum(b.buy_volume) - sum(b.sell_volume)) / nullif(sum(b.buy_volume) + sum(b.sell_volume), 0))::numeric, 2)
         AS imbalance,
       sum(b.volume) AS volume
FROM trade_bars_1m b JOIN markets m ON m.id = b.market_id
WHERE m.base = 'BTC' AND m.quote = 'USD' AND b.bucket > now() - interval '1 hour'
GROUP BY 1, 2 ORDER BY 1 DESC, 2;
```

Realized volatility per minute, from each second's close:

```sql
SELECT time_bucket('1 minute', bucket) AS minute, exchange,
       round((sqrt(sum(r * r)) * 10000)::numeric, 1) AS volatility_bps
FROM (
  SELECT b.bucket, m.exchange, ln(b.close / lag(b.close) OVER (PARTITION BY b.market_id ORDER BY b.bucket)) AS r
  FROM trade_bars_1s b JOIN markets m ON m.id = b.market_id
  WHERE m.base = 'BTC' AND m.quote = 'USD' AND b.bucket > now() - interval '30 minutes'
) returns
WHERE r IS NOT NULL GROUP BY 1, 2 ORDER BY 1 DESC, 2;
```

Bursts of large trades: minutes with three or more trades of $50,000 or more:

```sql
SELECT b.bucket, m.exchange, m.base || '-' || m.quote AS pair, b.large_trades,
       round(b.large_notional::numeric) AS large_notional, b.buy_volume > b.sell_volume AS buyers_led
FROM trade_bars_1m b JOIN markets m ON m.id = b.market_id
WHERE b.large_trades >= 3 ORDER BY b.bucket DESC LIMIT 50;
```

To see compression at once rather than wait for the job:

```sql
SELECT compress_chunk(c) FROM show_chunks('trades', older_than => interval '5 minutes') c;
```

## Good to know

- `db/schema.rb` is written from SQLite. On PostgreSQL trades and quotes have no primary key (a
  hypertable's unique indexes must name its time column) and their time columns are `timestamptz`, so a
  migration run on PostgreSQL does not rewrite the file (`config/environments/development.rb`).
- The migration that sets this up cannot be rolled back: a hypertable cannot be made a plain table again
  in place.
- Starting `create_hypertable` prints warnings about column types (`varchar`, `timestamp`); they are
  advice, not errors.
- In tests the background jobs are paused, so every aggregate is read in real time from the rows the
  test wrote (`test/models/timescale_test.rb`).
