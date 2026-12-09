# Prediction markets: Kalshi and Polymarket

Obelisk monitors binary prediction markets alongside crypto spot markets in the same in-memory
`Tape` shape (`Tick`, `BookChange`, `Print`) and persists contract metadata in `prediction_contracts`
(`PredictionContract`). Prices on both venues are normalized to quote decimals in `[0.00, 1.00]`.

## Contract metadata (`PredictionContract`)

Each contract row stores the venue's symbol, `event_id`, `question`, `outcome` (`Yes` / `No`),
optional `counterpart_symbol` (for binary pairs), `close_at`, `resolved_at`, normalized `status`
(`open`, `closed`, `settled`), exact decimal `settlement_price` (`ExactDecimal`), and raw venue
`metadata`. `PredictionContract.record!(exchange, contracts)` bulk-upserts rows in one statement
and links `market_id` for any watched `Market`.

## Polymarket

- **Catalog**: `GET https://gamma-api.polymarket.com/markets?active=true&closed=false&limit=100`
  (public, paginated by `offset`). Each binary market's `clobTokenIds` and `outcomes` expand into
  two USDC-quoted listings linked by `counterpart_symbol`.
- **Live feed**: public CLOB WebSocket `wss://ws-subscriptions-clob.polymarket.com/ws/market`
  (`polling? == false`, `settle == 0`). Subscribes with `{ type: "market", assets_ids: [...] }` and
  retunes dynamically via `operation: "subscribe"` / `"unsubscribe"`.
- **History**: public Data API `GET https://data-api.polymarket.com/trades` via `history` and
  `trades_page` (`history_direction == "backward"`).

| Ours | Polymarket field |
| --- | --- |
| `BookChange` (snapshot) | `book`: `bids[]`, `asks[]` of `{ price, size }` |
| `Tick` (from `book`) | **ours**: best bid/ask derived from non-zero book levels + `last_trade_price` |
| `BookChange` (delta) | `price_change`: `price_changes[]` (`BUY` -> bid, `SELL` -> ask, size `0` removes) |
| `Tick` (top of book) | `best_bid_ask` or `price_change`: `best_bid`, `best_ask` |
| `Print` | `last_trade_price` and Data API trades: `price`, `size`, `side`, `timestamp`, `id` / `transaction_hash` |

## Kalshi

- **Catalog**: public REST `GET https://api.elections.kalshi.com/trade-api/v2/markets?status=open&limit=200`
  (cursor-paginated). Integer cent prices (`0..100`) are converted to USD decimals (`0.00..1.00`,
  **ours**).
- **Dual-mode live feed**:
  - **Keyless polling (`polling? == true`)**: when `KALSHI_API_KEY_ID` or `KALSHI_PRIVATE_KEY` is
    absent, `Feed::Poller` polls `Exchange::Kalshi#poll` every `poll_interval` (2 s), reading
    `/markets/:ticker`, `/markets/:ticker/orderbook`, and `/markets/trades` (deduplicated in memory).
  - **Authenticated WebSocket (`polling? == false`)**: when both credentials are present, connects to
    `wss://api.elections.kalshi.com/trade-api/ws/v2` with RSA-PSS SHA256 headers
    (`KALSHI-ACCESS-KEY`, `KALSHI-ACCESS-TIMESTAMP`, `KALSHI-ACCESS-SIGNATURE`, signed over
    `"#{timestamp_ms}GET/trade-api/ws/v2"` via `Exchange::Kalshi::Auth`), subscribing to `ticker`,
    `orderbook_delta`, and `trade`.
- **History**: public REST `GET https://api.elections.kalshi.com/trade-api/v2/markets/trades` via
  `history` and `trades_page` (`history_direction == "backward"`).

| Ours | Kalshi field |
| --- | --- |
| `Tick#bid`, `ask`, `last` | `yes_bid`, `yes_ask`, `last_price` / `price` (cents / 100, **ours**) |
| `Tick#volume_24h` | `volume_24h` / `volume` |
| `BookChange` (bids) | `yes` levels `[price_cents, qty]` (cents / 100, **ours**) |
| `BookChange` (asks) | `no` levels inverted to YES asks `(100 - price_cents) / 100` (**ours**) |
| `BookChange` (delta) | `orderbook_delta`: signed `delta` applied to tracked level size (**ours**) |
| `Print` | `trade` / REST trades: `yes_price` (cents / 100), `count`, `taker_side` (`yes` -> `buy`, `no` -> `sell`), `trade_id` |

## Polling runner (`Feed::Poller`)

`Feed::Poller` is the REST-polling sibling to `Feed::Stream` for exchanges with `polling? == true`.
It polls every `exchange.poll_interval` seconds via `@clock.rest`, hands events to `@tape.heard`,
backs off on errors using `BACK_OFF` (`1, 2, 4, 8, 15, 30` s) with `@tape.failed`, idles when no
symbols are watched, and supports `retune(symbols)`.
