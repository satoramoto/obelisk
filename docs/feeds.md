# The feeds: where each figure comes from

Obelisk reads four exchanges' public market data over WebSocket: no keys, nothing that trades.
`bin/feeds` runs them (the `Feeds` model): one Async reactor, each exchange a fiber in it
(`Feed::Stream`), everything heard kept in memory in one shape (`Tape`), and once a second what
changed is saved from a thread of its own (`Tape::Writer`), so no fiber waits on SQLite. This is
opal's shape for its Vast processes (opal: `openspec/changes/vast-feeds-off-active-job`).

The Rust engine (`engine/`, `docs/engine.md`) is taking these feeds over, Coinbase first; this page stays
the specification both are held to. With `OBELISK_ENGINE=coinbase`, `bin/feeds` leaves Coinbase to it.

The source of truth for every figure is the exchange's own message. We keep each figure as the
exchange sent it; nothing is worked out except where this page says so (AGENTS.md, "Data
pipelines").

## One shape for four exchanges

| Ours | What it is | Saved as |
| --- | --- | --- |
| `Tick` | top of book and last price of one market | `tickers`: one row a market, replaced; `quotes`: every market's latest, sampled once a second (`docs/timescale.md`) |
| `BookChange` | a book snapshot, or levels set (size 0 removes) | `book_snapshots`: the top 25 levels a side, one row a market, replaced about once a second |
| `Print` | one trade | `candles`: one-minute bars built from the trades; `trades`: each one as sent, the last 15 minutes kept on SQLite (`Trade::KEEP`), all of them on PostgreSQL (`docs/timescale.md`) |

A market is `[exchange, symbol]` in the exchange's own symbol (`BTC-USD`, `BTC/USD`, `BTC_USD`,
`BTC_USDT` on Gate), and the `markets` row says the pair in our names (`BTC`, `USD`).

## What is watched

Only what the person watches, never the whole market. The watchlist is the `watches` table, one row a
pair (`Watch`), changed from the Desk's pair browser (`docs/desk.md`). Each exchange's feed hears
every listing of a watched pair on that exchange (`Watch.symbols_by_exchange`, from `listings`), and
nothing else. A new database starts watching BTC, ETH and SOL against USD on Coinbase, Kraken and Crypto.com; Gate starts with nothing, as it is watched for
its USDT markets
(`config/markets.yml`, `bin/rails db:seed`).

The feeds follow the watchlist without a restart: every `Feeds::WATCH` (2) seconds a fiber asks the
writer's thread for it, and when it changed, the markets a new watch needs are added (and the writer
reads their ids) before each stream sends its exchange `subscribe` for what was added and
`unsubscribe` for what was removed, on the connection already open (`Feed::Stream#retune`). A feed left
with nothing to hear closes its connection and waits; it connects again when a pair it lists is
watched. Saved history of a market no longer watched stays; the Desk shows only watched pairs.

## Catalogs

What the exchanges list, for the pair browser (`Listing`, `PairCatalog`): read by the feeds process
when it starts and every six hours (`Catalog::EVERY`), in a fiber, and saved through the writer's
thread. `bin/rails catalog:refresh` reads them now. Reading a catalog subscribes to nothing. A catalog
that fails or comes back empty leaves the listings saved before as they were; a market the exchange
no longer lists is removed.

| Exchange | Source | Kept |
| --- | --- | --- |
| Coinbase | `GET https://api.coinbase.com/api/v3/brokerage/market/products?product_type=SPOT` (public, no key; [reference](https://docs.cdp.coinbase.com/coinbase-app/advanced-trade-apis/rest-api)) | `products[]` with `product_type` SPOT, `status` online, not `trading_disabled` or `is_disabled`, and no `alias`: `product_id`, `base_currency_id`, `quote_currency_id`, `base_name` (the asset's name the browser shows) |
| Kraken | WebSocket v2 `instrument` channel's snapshot, then the connection closes ([reference](https://docs.kraken.com/api/docs/websocket-v2/instrument)). Kraken's REST `AssetPairs` spells pairs the older way (`XBT/USD`); this one spells them as the feed does (`BTC/USD`). | `data.pairs[]` with `status` online: `symbol`, `base`, `quote` |
| Crypto.com | `GET https://api.crypto.com/exchange/v1/public/get-instruments` (public; [reference](https://exchange-docs.crypto.com/exchange/v1/rest-ws/index.html#public-get-instruments)) | `result.data[]` with `inst_type` CCY_PAIR and `tradable`: `symbol`, `base_ccy`, `quote_ccy` |
| Gate | `GET https://api.gateio.ws/api/v4/spot/currency_pairs` (public; [reference](https://www.gate.com/docs/developers/apiv4/en/#list-all-currency-pairs-supported)) | pairs with `trade_status` tradable: `id`, `base`, `quote`, `base_name`. Each also carries its `fee` in percent; `config/fees.yml` holds the one used (`docs/arbitrage.md`) |

A pair is the same pair on every exchange when its base and quote codes are equal: `BTC-USD`, `BTC/USD`
and `BTC_USD` are one row in the browser. USD, USDC and USDT stay different pairs.

Coinbase lists most USDC products as an `alias` of the USD product (`BTC-USDC` is `BTC-USD`'s book;
seen 2026-12-02, 401 of 903 spot products). Subscribing to the alias sends messages under the USD id,
so a watched `PEARL-USDC` never got a price of its own. Those products are left out: on Coinbase the
pair is its USD listing.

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

## Gate

Spot WebSocket v4, `wss://api.gateio.ws/ws/v4/`. Reference:
https://www.gate.com/docs/developers/apiv4/ws/en/

Read-only, like the rest: Gate is watched for the markets where PEARL and other small coins trade
against USDT (`docs/arbitrage.md`). Subscribes with one request a channel and market, each
`{time, channel, event, payload}`: `spot.tickers` and `spot.trades` with `[symbol]`, and
`spot.order_book` with `[symbol, "20", "1000ms"]`. Its numbers are strings.

| Ours | Gate field |
| --- | --- |
| `Tick#bid`, `ask` | `spot.tickers` result's `highest_bid`, `lowest_ask`; Gate sends no sizes with them, so `bid_size` and `ask_size` are empty |
| `Tick#last`, `volume_24h` | `last`, `base_volume` |
| `Tick#change_24h` | `change_percentage` (percent) |
| `Tick#at` | the message's `time_ms`: the ticker has no time of its own |
| `BookChange` | `spot.order_book` result: `bids`, `asks` as `[price, size]`, `t` (milliseconds), `s` (symbol) |
| `Print` | `spot.trades` result: `id`, `price`, `amount`, `side`, `create_time_ms` |

`spot.order_book` sends the best 20 levels a side whole at each push, so each one replaces the book
and there is no sequence to lose. The messages saved in `test/fixtures/files/gate/` were trimmed
from a live capture on 2026-12-03.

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
messages, Kraken 3, Crypto.com 1, Gate 3 a market (plus each heartbeat answer, about one every 30 seconds). A
watchlist change sends, on each exchange that lists the pair, Coinbase 3 messages, Kraken 3,
Crypto.com 1 and Gate 3 for what was added, and as many for what was removed. The catalogs cost four requests
(three GETs and one short WebSocket connection) when the feeds start and every six hours. A failed
connection waits 1, 2, 4, 8, 15, then 30 seconds before the next, so a dead exchange costs at most two
connections a minute. The exchanges' published connection and subscription limits are not yet
written here: add each with its citation when the feeds run against the live exchanges.

## Not yet proved

- The catalogs (`coinbase/products.json`, `kraken/instrument.json`, `cryptocom/get_instruments.json`)
  are written from the references; none has been compared with a live read. Nor has subscribing and
  unsubscribing on an open connection (each exchange's `unsubscribe`) been run against the exchanges.
- Crypto.com's `book.update` shape: the live feed sent only snapshots, so `cryptocom/book_update.json`
  is still the reference's shape. Every other saved message was compared with a live capture on
  2026-12-01.
- Whether Coinbase's `market_trades` `side` is the taker's or the maker's side. Its REST ticker's is
  documented as the maker's; a backfill beside the feed compares the two (`docs/backfill.md`).
- Kraken's book checksum.
- Whether Gate keeps a quiet connection open. Nothing is sent to it but subscriptions, and a pair
  that trades rarely may send nothing for longer than `Feed::Stream::STALE` (45 s); the feed would then
  reconnect. Gate's `spot.ping` would keep it open if that happens.
- How often Gate's book channel actually pushes at `1000ms` on a quiet pair.
- No drift gauge yet: the feeds have no second source to compare against. When there is a REST read of
  each ticker, the gap between the two is the drift.
