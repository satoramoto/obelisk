# Trade history

Obelisk keeps every trade of the markets it watches, back to each market's first, in TimescaleDB:
the feeds save each trade as it happens, and `bin/history` reads the rest from the exchange, slowly,
until there is nothing older to read. PostgreSQL only: SQLite keeps 15 minutes of trades.

    OBELISK_DATABASE=postgres bin/history                # reads until every market is complete; ^C stops it
    OBELISK_DATABASE=postgres bin/rails history:status   # how far back each market is
    MISSING=1 OBELISK_DATABASE=postgres bin/rails history:status   # and how many ids are missing (slow)

## What is read, and in what order

`config/history.yml` names the markets, in order: on each exchange a market is read to its first trade
before the next one starts, and each exchange reads in a fiber of its own (`TradeHistory::Reader`).
Today it is PEARL-USD, whose history is short, then BTC-USD, on Coinbase. Kraken comes next for the
same pairs, and XMR, which Coinbase does not list, with it.

Each market has a row in `trade_histories` (`TradeHistory`): the newest trade id the reading started
from, the oldest reached and when that trade was, when the first trade was reached, the requests sent
(`pages`), the trades read and saved, and the last error and when. A restart starts from the oldest id
reached.

## Coinbase, by trade id

| Request | Page | Pace | Fields |
| --- | --- | --- | --- |
| `GET https://api.exchange.coinbase.com/products/{product}/trades?limit=1000&after={id}` ([reference](https://docs.cdp.coinbase.com/exchange/reference/exchangerestapi_getproducttrades), [paging](https://docs.cdp.coinbase.com/exchange/rest-api/pagination.md)) | 1,000, newest first; `after` asks for the trades older than that id | 0.25 s (`Exchange::Coinbase#trades_pause`) | `trade_id`, `side`, `size`, `price`, `time` |

- **The ids are Coinbase's own.** Coinbase numbers a product's trades 1, 2, 3, ... in order, and the
  Exchange REST, the Advanced Trade REST and the Advanced Trade feed give the same id for the same trade
  (read on 2026-12-05: BTC-USD's newest was 1166200199 on both RESTs). So a trade the feeds saved is
  found by its id and left as it is (`Trade.fill!`), and the history is complete exactly when every id
  from 1 to the newest has a row: `TradeHistory#missing` counts the ones that do not (ours, worked out
  from the rows saved).
- **The side is the maker's**, as the docs say of this REST and of Advanced Trade's: `buy` means the
  resting order was a buy, so the price ticked down. Whose side the feed reports is not yet proved
  (`docs/backfill.md`, "What a run tells us").
- **A shorter page is the first.** The page that brings back fewer than 1,000 trades holds the market's
  first trade, and the market is complete.
- **Pace.** Coinbase's docs we could read do not state this REST's public limit; the feeds' notes take
  it as 10 requests a second. Four a second leaves the feeds and `backfill:trades` room. A page that
  fails is tried after 2, 4 and 8 s (`History.attempt`), then counted, kept as the last error, and asked
  for again after a minute (`TradeHistory::RETRY`): the reading is meant to run for days.

## How long and how big

BTC-USD had 1,166,200,199 trades on 2026-12-05: 1.17 million pages, about 3.4 days at four a second.
PEARL-USD's are far fewer. The first runs' figures are in the pull request that added this. Trades are
kept in day-long chunks, each compressed once the whole day is more than 5 minutes old
(`docs/timescale.md`), so a day the reading has passed is compressed within a minute or so.

## Not yet

- **The bars.** History goes into `trades`, not into the continuous aggregates: `trade_bars_1s` keeps 2
  days and the minute bars are rolled up from it, so folding years in needs its own plan.
- **A gap after the reading.** The reading starts at the newest trade and goes back. A gap the feeds
  leave later (a restart, an outage) is above where it started; `MISSING=1` shows it, and filling it
  is the next piece.
- **Kraken, Gate, Crypto.com.** Kraken's trade history reads forward from its first trade, a request
  every two or three seconds by its public limits. Gate's REST reaches 30 days back; deeper needs its
  bulk files. Crypto.com's depth is not yet known.
