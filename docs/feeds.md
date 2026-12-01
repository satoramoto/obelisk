# The feeds: where each figure comes from

Obelisk reads three exchanges' public market data over WebSocket: no keys, nothing that trades.
`bin/feeds` runs them (the `Feeds` model): one Async reactor, each exchange a fiber in it
(`Feed::Stream`), everything heard kept in memory in one shape (`Tape`), and once a second what
changed is saved from a thread of its own (`Tape::Writer`), so no fiber waits on SQLite. This is
opal's shape for its Vast processes (opal: `openspec/changes/vast-feeds-off-active-job`).

The source of truth for every figure is the exchange's own message. We keep each figure as the
exchange sent it; nothing is worked out except where this page says so (AGENTS.md, "Data
pipelines").

## One shape for three exchanges

| Ours | What it is | Saved as |
| --- | --- | --- |
| `Tick` | top of book and last price of one market | `tickers`: one row a market, replaced |
| `BookChange` | a book snapshot, or levels set (size 0 removes) | `book_snapshots`: the top 25 levels a side, one row a market, replaced about once a second |
| `Print` | one trade | `candles`: one-minute bars built from the trades; `trades`: each one as sent, the last 15 minutes kept (`Trade::KEEP`) |

A market is `[exchange, symbol]` in the exchange's own symbol (`BTC-USD`, `BTC/USD`, `BTC_USD`), and
the `markets` row says the pair in our names (`BTC`, `USD`). The markets watched are in
`config/markets.yml`.

## Coinbase

Advanced Trade WebSocket, `wss://advanced-trade-ws.coinbase.com`. Reference:
https://docs.cdp.coinbase.com/coinbase-app/advanced-trade-apis/websocket/websocket-channels

Subscribes to `ticker`, `level2` and `market_trades` for every symbol, and `heartbeats` so a quiet
connection stays open. Market data channels need no key.

| Ours | Coinbase field |
| --- | --- |
| `Tick#bid`, `bid_size` | `ticker` event's `tickers[].best_bid`, `best_bid_quantity` |
| `Tick#ask`, `ask_size` | `best_ask`, `best_ask_quantity` |
| `Tick#last` | `price` |
| `Tick#volume_24h` | `volume_24_h` |
| `Tick#change_24h` | `price_percent_chg_24_h` (percent) |
| `Tick#at` | the message's `timestamp` |
| `BookChange` | `l2_data` events: `type` snapshot or update, `updates[]` of `side` (`bid`, `offer`), `price_level`, `new_quantity` |
| `Print` | `market_trades` events' `trades[]`: `trade_id`, `price`, `size`, `side`, `time` |

`sequence_num` counts every message on the connection. One skipped is a gap: the connection is
dropped and the next one starts from a fresh snapshot.

## Kraken

WebSocket v2, `wss://ws.kraken.com/v2`. Reference: https://docs.kraken.com/api/docs/websocket-v2/ticker,
`/book`, `/trade`.

Subscribes to `ticker`, `book` at depth 25 and `trade` (no trade snapshot). Its numbers are JSON
numbers, not strings.

| Ours | Kraken field |
| --- | --- |
| `Tick#bid`, `bid_size`, `ask`, `ask_size` | `ticker` data's `bid`, `bid_qty`, `ask`, `ask_qty` |
| `Tick#last`, `volume_24h` | `last`, `volume` |
| `Tick#change_24h` | `change_pct` (percent) |
| `Tick#at` | `timestamp` (**ours**, when we read it, if a message has none) |
| `BookChange` | `book` data: `bids[]`, `asks[]` of `price`, `qty`; `timestamp` (**ours**, when we read it, if absent) |
| `Print` | `trade` data: `trade_id`, `price`, `qty`, `side`, `timestamp` |

Kraken keeps only the subscribed depth and does not say when a level falls below it, so our book
trims itself to 25 levels a side after every change. Kraken's `checksum` is not verified yet.

## Crypto.com

Exchange API v1 market WebSocket, `wss://stream.crypto.com/exchange/v1/market`. Reference:
https://exchange-docs.crypto.com/exchange/v1/rest-ws/index.html#websocket-subscriptions

Waits one second after connecting before subscribing, as the reference asks. Subscribes to
`ticker.{symbol}`, `book.{symbol}.10` and `trade.{symbol}` in one request. Answers every
`public/heartbeat` with `public/respond-heartbeat` and the same `id`, or the exchange closes the
connection.

| Ours | Crypto.com field |
| --- | --- |
| `Tick#bid`, `bid_size`, `ask`, `ask_size` | `ticker` data's `b`, `bs`, `k`, `ks` |
| `Tick#last`, `volume_24h` | `a`, `v` |
| `Tick#change_24h` | `c`, a fraction (**ours**: times 100, for percent) |
| `Tick#at` | `t` (milliseconds) |
| `BookChange` | `book` (snapshot) and `book.update` data: `bids`, `asks` as `[price, size, orders]`, `t`, `u`, `pu` |
| `Print` | `trade` data: `d` (id), `p`, `q`, `s`, `t` |

On the live feed a `book.{symbol}.10` subscription sends a full `book` snapshot each time (seen
2026-12-01: no `book.update` in a 25 s capture), so each one replaces the book. If `book.update`
deltas do arrive, each names the update before it (`pu`); one that does not follow the last is a gap.

## Candles

A one-minute bar per market from its trades: open, high, low, close, volume and count. `bid_close`
and `ask_close` are **ours**: the ticker's top of book when the bar was last written. A bar is
written every second while it is open, and sealed two seconds after its minute ends; a trade for a
sealed bar is counted (`Tape#late`) and left out. A minute with no trades has no bar;
`PriceHistory` carries the last close forward.

## How stale a figure can be

- Tickers and books: about a second behind the feed (the drain interval, `Feeds::FLUSH`).
- A feed that hears nothing for 45 seconds (`Feed::Stream::STALE`) reconnects. Every exchange here
  sends at least a heartbeat well inside that.
- `feeds.last_message_at` is the reading's age; `feeds { ageSeconds }` in the query API shows it.

## Requests sent

Market data streams are pushed, so the only requests are subscriptions: per connection, Coinbase 4
messages, Kraken 3, Crypto.com 1 (plus each heartbeat answer, about one every 30 seconds). A failed
connection waits 1, 2, 4, 8, 15, then 30 seconds before the next, so a dead exchange costs at most two
connections a minute. The exchanges' published connection and subscription limits are not yet
written here: add each with its citation when the feeds run against the live exchanges.

## Not yet proved

- Crypto.com's `book.update` shape: the live feed sent only snapshots, so `cryptocom/book_update.json`
  is still the reference's shape. Every other saved message was compared with a live capture on
  2026-12-01.
- Whether Coinbase's `market_trades` `side` is the taker's or the maker's side.
- Kraken's book checksum.
- No drift gauge yet: the feeds have no second source to compare against. When there is a REST read of
  each ticker, the gap between the two is the drift.
