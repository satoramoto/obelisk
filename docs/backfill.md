# Backfill

`bin/rails backfill:trades` fills in the last 72 hours (`HOURS=` 1 to 168) of every watched market
from each exchange's public REST trade history: no keys, nothing that trades (`Backfill`).

    bin/rails backfill:trades            # the last 72 hours
    HOURS=24 bin/rails backfill:trades   # the last day

It reads trades, not candles, so every figure it adds is worked out the way the feeds' are, from the
same trades the WebSocket sends (AGENTS.md, "Data pipelines"):

- **On PostgreSQL** each trade goes into `trades`, and the bars (`trade_bars_1s`, `_1m`, `_1h`) are
  refreshed from the start of the backfill on (`Timescale.refresh_bars!`), since their policies only
  look back minutes to a day. Raw trades are kept for good and the second bars 2 days
  (`docs/timescale.md`); the minute and hour bars are worked out before the seconds go. A market's
  whole history, back to its first trade, is `bin/history`'s (`docs/history.md`).
- **On either store** each whole minute read becomes a minute candle, which is what the Desk's chart
  draws (`Desk::Chart`, `PairCandles`). At 15m the chart's 300 candles reach back 75 hours.

## Run it again, beside the feeds

It is safe to run while `bin/feeds` or the engine is writing, and as often as you like:

- A trade already saved, by a feed or a backfill before, is left as it is. Which are saved is read by
  the exchange's trade id within a second of each page (`Trade.fill!`), so a time the REST and the
  WebSocket write a little differently does not make a second row.
- A minute that already has a candle keeps it (`Candle.fill!`): the feeds' has the top of book too. The
  minute the window starts in, of which only part was read, and the minutes from now on, which the
  feeds are writing, are left out.
- A market that fails (a timeout, a rate limit after four tries) stops; what was read before is kept,
  and the others go on. The task prints one line a market and exits 1 if any stopped.

## Where each exchange's history comes from

| Exchange | Request | Page | Pace | Fields |
| --- | --- | --- | --- | --- |
| Coinbase | `GET https://api.coinbase.com/api/v3/brokerage/market/products/{product}/ticker?limit=&start=&end=` ([reference](https://docs.cdp.coinbase.com/api-reference/advanced-trade-api/rest-api/public/get-public-market-trades)) | 1,000, newest first; `start`/`end` in seconds | 0.15 s | `trade_id`, `price`, `size`, `side`, `time`, as `market_trades` sends them |
| Kraken | `GET https://api.kraken.com/0/public/Trades?pair=&since=&count=` ([reference](https://docs.kraken.com/api-reference/market-data/get-recent-trades)) | 1,000, oldest first; `since` and `last` in nanoseconds | 1 s | `[price, volume, time, b/s, m/l, misc, trade_id]`; `b` is a buy. Pairs in the older spelling: BTC is XBT, DOGE is XDG (`Exchange::Kraken#rest_pair`) |
| Gate | `GET https://api.gateio.ws/api/v4/spot/trades?currency_pair=&limit=&from=&to=` ([reference](https://www.gate.com/docs/developers/apiv4/en/#retrieve-market-trades)) | 1,000, newest first; `from`/`to` in seconds | 0.1 s | `id`, `price`, `amount`, `side`, `create_time_ms`, as `spot.trades` sends them |
| Crypto.com | `GET https://api.crypto.com/exchange/v1/public/get-trades?instrument_name=&count=&start_ts=&end_ts=` ([reference](https://exchange-docs.crypto.com/exchange/v1/rest-ws/index.html)) | 150, newest first; `start_ts`/`end_ts` in nanoseconds | 0.1 s | `d`, `p`, `q`, `s`, `t` (milliseconds), as the `trade` channel sends them |

Coinbase, Crypto.com and Gate are read backward a page at a time (`History::Backward`): each page asks for
the trades up to the oldest one already read, and a trade it repeats is left out by its id. If more
trades share one second (Coinbase, Gate) or one millisecond (Crypto.com) than a page holds, the rest of that
instant is skipped and counted ("crowded instants may be short").

Each page that fails is tried again after 2, 4 and 8 seconds (`History.attempt`); Kraken answers its
rate limit as an `error` in a 200, which counts as a failure.

## What a run tells us

A trade the feed saved and the backfill read again is counted, and so is whether both gave it the same
side ("N already saved (M with the same side)"). Coinbase documents the REST ticker's `side` as the
**maker's** side; whose side `market_trades` reports is not yet proved (`docs/feeds.md`). If a run
beside the Coinbase feed shows the sides disagree, the WebSocket's is the taker's.

## Not yet proved

- How far back Crypto.com's `get-trades` goes; a short history ends the market's read early, and its
  line shows how many trades were read.
- That each REST trade id is the WebSocket's for the same trade. Kraken's and Crypto.com's saved pages
  match their saved WebSocket trades; Coinbase's reference shows a UUID as its example. A run beside the
  feeds settles it: "already saved" well above zero means the ids match.
- Whether Coinbase's `start`/`end` take whole seconds only (assumed) and whether `limit` caps at 1,000.

## Trades with the same timestamp

Coinbase executions can share a timestamp and arrive in different orders across REST responses.
The backfill uses the numeric trade ID to break timestamp ties when choosing a minute's open and
close. Live verification on 2026-12-06 used 5,144 Coinbase BTC-USD trades for 2026-12-05 17:00 UTC,
through the backfill and GraphQL candle field. The open, high, low, close, volume and trade count
matched the source executions ordered by timestamp and trade ID.

## Live progress and queue order

The Desk's top-right Backfill control follows the latest run started by either
`backfill:trades` or desktop catch-up. Progress is saved after every page and market,
and the Desk refreshes it each second. Trades read include trades already present.
Minutes added are reported when a market finishes. Completion counts markets whose
reader finished, including readers that exhausted the exchange's available history.

Prioritize moves one queued market, or all queued markets of a pair, ahead of other
queued work within each venue. An active market finishes first. Queue edits and
claims lock the same run so simultaneous updates preserve counters and order.
Priorities belong to that run. Starting another run gives it a new queue.
The GraphQL `backfill` field exposes the same progress and fixed UTC time window.

An interrupted run is marked stopped when the process can handle the interruption.
A hard kill cannot save a final status. The run's `updatedAt` gives the last saved
progress time. A new run creates fresh progress.
