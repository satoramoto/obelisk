# Trade history

Obelisk keeps every trade of the markets it watches, back to each market's first (or as far as the
exchange's REST archive reaches), in TimescaleDB: the feeds save each trade as it happens, and
`bin/history` reads the rest from each exchange, slowly, until exhausted. PostgreSQL only: SQLite
keeps 15 minutes of trades.

    OBELISK_DATABASE=postgres bin/history                # reads every watched market until complete; ^C stops it
    MODE=config OBELISK_DATABASE=postgres bin/history    # reads config/history.yml instead
    OBELISK_DATABASE=postgres bin/rails history:status   # direction, cursor progress, candles added, exhausted
    MISSING=1 OBELISK_DATABASE=postgres bin/rails history:status   # and how many numeric ids are missing (slow)

## What is read, and in what order

By default `bin/history` reads every market on the watchlist (`TradeHistory.for_watched!`, via
`Watch.symbols_by_exchange`), falling back to `config/history.yml` when nothing is watched (or when
`MODE=config` is passed). On each exchange a market is read until exhausted before the next one
starts, and each exchange reads in a fiber of its own (`TradeHistory::Reader`).

Each market has a row in `trade_histories` (`TradeHistory`): its paging `direction` (`backward` or
`forward`), `cursor` and `newest_cursor`, oldest and newest trade timestamps (and numeric trade IDs
where the exchange uses them), `source_exhausted`, `completed_at`, `pages`, `trades_read`,
`trades_saved`, `candles_added`, and `last_error` / `last_error_at`. A restart picks up from the
saved `cursor`.

## Standardized paging contract (`trades_page`)

Every exchange implements `history_direction`, `trades_pause`, and
`trades_page(symbol, cursor: nil, direction: history_direction, get:)`, returning
`{ prints:, next_cursor:, exhausted: }`:

| Exchange | Direction | Request | Page | Pace | Cursor / Limit |
| --- | --- | --- | --- | --- | --- |
| Coinbase | `backward` | `GET https://api.exchange.coinbase.com/products/{product}/trades?limit=1000&after={id}` | 1,000, newest first | 0.25 s | Numeric `trade_id`; shorter page is the market's first |
| Kraken | `forward` | `GET https://api.kraken.com/0/public/Trades?pair={pair}&since={ns}&count=1000` | 1,000, oldest first | 2.0 s | Nanosecond `last`; exhausted when empty, short, or `last == since` |
| Gate | `backward` | `GET https://api.gateio.ws/api/v4/spot/trades?currency_pair={pair}&limit=1000&to={sec}` | 1,000, newest first | 0.2 s | Unix second `to`; REST archive reaches 30 days back |
| Crypto.com | `backward` | `GET https://api.crypto.com/exchange/v1/public/get-trades?instrument_name={pair}&count=150&end_ts={ns}` | 150, newest first | 0.2 s | Nanosecond `end_ts`; exhausted when empty, short, or stalled |

Any venue that implements `trades_page` (including prediction-market venues with non-numeric trade
IDs such as UUIDs or hashes) works automatically with `TradeHistory` and `TradeHistory::Reader`.

## Candles, bars, and gap filling

- **Minute candles.** Each page builds minute candles for strictly interior complete minutes via
  `Backfill::Minutes` and inserts them with `Candle.fill!`, incrementing `candles_added`. Minutes
  already saved by the feeds are kept as they are.
- **Timescale bars.** When `Timescale.enabled?`, `TradeHistory::Reader` refreshes the continuous
  aggregates (`Timescale.refresh_bars!`) every `TradeHistory::LOG_EVERY` pages and when a market
  finishes.
- **Post-start gaps.** `TradeHistory#fill_gap!` reads trades newer than `newest_traded_at` up to
  `now` via `exchange.history`, closing feed outages or restarts and advancing `newest_traded_at`.
- **Retries.** A page that fails is tried after 2, 4 and 8 s (`History.attempt`), then counted, kept
  as the last error, and asked for again after a minute (`TradeHistory::RETRY`).
