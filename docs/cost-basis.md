# Cost basis: Satoshi's own fills, lots and gains

Status: built, 2026-12-03. The tables, the lot engine and the query came first; the Coinbase and Kraken
importers second. The first live sync runs on the Mac. Every figure here is ours, worked out from
the fills each exchange reports. None is read from an exchange, and none of it is tax advice.

## What it does

Satoshi trades on Coinbase and Kraken (2026-12-03: not Crypto.com, so it has no importer). Obelisk pulls
their own fills (every execution of every order), and later their deposits and withdrawals, from each
exchange's account API, keeps them as the
exchange sent them, and replays them into **lots**: every buy opens a lot, every sell closes lots. Which
lots a sell closes is the **strategy**, and the point is to see them side by side:

| Strategy | A sell closes first | Tends to |
| --- | --- | --- |
| FIFO | the oldest lot | more long-term gains; what brokers use unless told otherwise |
| LIFO | the newest lot | short-term gains near today's price |
| HIFO | the lot that cost the most per coin | the smallest gain (or largest loss) on each sell |

Lots are **pooled** for the whole account (`universal`) or for each exchange (`venue`). The second is
how US rules have counted crypto since 1 January 2025, wallet by wallet, so a sell on Kraken can only
close lots held on Kraken. Both are there to compare.

## The query

    {
      fifo: costBasis(strategy: FIFO) { ...basis }
      lifo: costBasis(strategy: LIFO) { ...basis }
      hifo: costBasis(strategy: HIFO, pooling: VENUE) { ...basis }
    }
    fragment basis on CostBasis {
      realized realizedShortTerm realizedLongTerm openCost warnings
      openLots { asset venue acquiredAt quantity cost unitCost }
      disposals { asset venue disposedAt quantity proceeds cost gain term acquiredVenue }
    }

Money is the `Decimal` scalar: exact decimal text (`"0.123456789012345678"`), never a float. Each
strategy is one statement, however many fills there are (`test/graphql/cost_basis_query_test.rb`).

## How the lots are worked out (`app/models/cost_basis.rb`)

- Fills are replayed in the order they executed. A buy opens a lot of `base_moved` coins costing
  `quantity × price + fee` dollars. A sell takes `base_moved` coins out of the pool, lot by lot in the
  strategy's order, and brings in `quantity × price − fee`.
- A lot partly sold is split in proportion, the cost rounded to 18 places and the rest left on the lot,
  so what was sold and what is held always add up to what was paid, exactly. A sell's proceeds are split
  over the lots it closed the same way.
- Long term means held more than a year: sold after the anniversary of the day it was bought.
- Coins sold that no lot covers (bought somewhere Obelisk never saw, or moved in from a wallet) are a
  disposal with no cost; no gain is counted for them, and they show, so the gap is visible.
- Fees: Coinbase and Kraken charge in the quote currency, which goes into the cost or comes off the
  proceeds. Crypto.com may charge in the coin bought, which comes off the lot. A fee in a third asset
  (CRO) is not counted yet, and a warning says so.
- Quote currencies USD, USDC and USDT count as dollars, one for one. A fill quoted in a coin (ETH-BTC)
  needs that coin's dollar price at the time, which Obelisk does not keep yet, so it is left out with a
  warning. It is also a sale of the quote coin, which the next step handles.

### A worked example (`test/models/cost_basis_test.rb`)

Buy 1 BTC at 100 (fee 1), 1 at 300, 1 at 200; then sell 1.5 at 400 (fee 2), proceeds 598.

| | Lots closed | Cost | Realized | Still held, at cost |
| --- | --- | --- | --- | --- |
| FIFO | 1 @ 101, 0.5 @ 300 | 251 | 347 | 350 |
| LIFO | 1 @ 200, 0.5 @ 300 | 350 | 248 | 251 |
| HIFO | 1 @ 300, 0.5 @ 200 | 400 | 198 | 201 |

## The tables

`fills` and `transfers` (`db/migrate/20261203170000_create_fills.rb`, `..._create_transfers.rb`), one row
per exchange record, unique on `(venue, fill_id)` and `(venue, transfer_id)` so a re-sync never counts
anything twice. `message` keeps the exchange's own record, as the feeds keep theirs. Amounts are exact
decimals kept as text and read back as BigDecimal (`ExactDecimal`): SQLite turns a `decimal` column into
a float, and Rails binds a BigDecimal as a float too, so neither is used for money.

## Where the fills come from

Both exchanges offer keys that can read history and do nothing else. Nothing here can place an order
or move money.

| | Fills | Deposits and withdrawals (next) | Paging | Signing |
| --- | --- | --- | --- | --- |
| Coinbase | `GET /api/v3/brokerage/orders/historical/fills` (`entry_id`, `order_id`, `product_id`, `side`, `price`, `size`, `size_in_quote`, `commission`, `trade_time`, `trade_type`) | `GET /v2/accounts/:id/transactions` (`send`, `receive`; also app `buy`, `sell`, `trade` that are not Advanced fills) | `cursor` | CDP key, ES256 JWT per request |
| Kraken | `POST /0/private/TradesHistory` (txid, `ordertxid`, `pair`, `time`, `type`, `price`, `vol`, `fee`, `margin`) | `POST /0/private/Ledgers`, `type` deposit / withdrawal | `with_cursor`, 100 a page; Ledgers 50 | API key + HMAC-SHA512, nonce |

Sources: Coinbase [list fills](https://docs.cdp.coinbase.com/api-reference/advanced-trade-api/rest-api/orders/list-fills),
[key scopes](https://docs.cdp.coinbase.com/coinbase-app/advanced-trade-apis/rest-scopes),
[key authentication](https://docs.cdp.coinbase.com/coinbase-app/authentication-authorization/api-key-authentication),
[transactions](https://docs.cdp.coinbase.com/coinbase-app/track-apis/transactions); Kraken
[trades history](https://docs.kraken.com/api-reference/account-data/get-trades-history),
[asset pairs](https://docs.kraken.com/api-reference/market-data/get-tradable-asset-pairs),
[authentication](https://docs.kraken.com/exchange/guides/rest/authentication),
[ledgers](https://docs.kraken.com/api-reference/account-data/get-ledgers-info).

### The importers (`app/models/account/`)

`Account::Coinbase` and `Account::Kraken`, on the standard library (Net::HTTP, and OpenSSL for the ES256
JWT and HMAC-SHA512), no new gems. In Ruby, not the Rust engine: a sync is a few minutes of light
requests, and Rails owns everything Satoshi changes. The signers move to the engine when trading does.

- **Each sync starts at the newest fill saved** (`Fill.newest`), so the first one backfills everything
  and the next asks only for what is new. A fill already saved is left as it is (unique on the
  exchange's id), so overlap costs nothing.
- **Coinbase**: spot fills only (`product_types=SPOT`), `trade_type` FILL only. A fill sized in the quote
  (`size_in_quote`) is converted to coins at its price: that quantity is ours.
- **Kraken**: the pair (XXBTZUSD) becomes its coins through the public AssetPairs' `wsname` (XBT/USD),
  with Kraken's older names put right (XBT is BTC, XDG is DOGE). A margin trade is a position, not coins
  held, so it is left out. History calls cost points that refill slowly, so a sync waits 6 seconds
  between pages: a few thousand trades take a few minutes.
- Tested on the documented response shapes (`test/fixtures/files/coinbase/historical_fills.json`,
  `kraken/trades_history*.json`, `kraken/asset_pairs.json`), Kraken's signer on Kraken's own worked
  example, Coinbase's JWT by verifying it with the key's public half, and end to end from Coinbase's
  message to `costBasis` (`test/integration/cost_basis_truth_test.rb`). None of these shapes has been
  compared with a live answer yet: the first real sync does that.
- **Coinbase has two histories.** Advanced Trade fills cover orders placed in Advanced. Buys, sells and
  converts in the simple Coinbase app, and every send and receive, are v2 transactions, read with the
  same view key, one account at a time. Buys and sells now appear in the History layout; see below.

## The keys

Each key is **read-only** and comes from 1Password or the installed app’s macOS Keychain. Never put one in the
repository, not in the database, not in Rails credentials.

**Coinbase** (made 2026-12-03, ECDSA: `op://Opal/Coinbase Obelisk Read/x3c6lszjix7wleilh544bfcxty`). The portal makes Ed25519 keys unless told otherwise, and Coinbase refuses them. At portal.cdp.coinbase.com,
API Keys, Secret API Keys, Create API key; permissions **View** only, signature algorithm **ECDSA**
(Coinbase's APIs sign with ES256 only). `COINBASE_KEY` is the key file as Coinbase gives it, the JSON with
`name` (`organizations/…/apiKeys/…`) and `privateKey` (a PEM). `COINBASE_KEY_NAME` and
`COINBASE_PRIVATE_KEY` apart work too.

**Kraken.** Settings, Connections & API, Create API key. Tick only: Funds, **Query**; Orders and trades,
**Query open orders & trades** and **Query closed orders & trades**; Data, **Query ledger entries**.
Leave deposit, withdraw, create, modify and cancel unticked. In 1Password, the API key as `username` and
the private key as `credential`, then uncomment its two lines in `config/accounts.env`.

An IP allowlist is optional on both; it only helps once the sync runs from a fixed address.

**A key that can do more is refused.** Before reading anything, each sync asks the exchange what the key
may do, and stops with an error saying how to replace the key if it may trade or move money:

- **Coinbase** answers `GET /api/v3/brokerage/key_permissions` with `can_view`, `can_trade` and
  `can_transfer`. Both of the last two must be `false`; one left out counts as `true`
  ([key permissions](https://docs.cdp.coinbase.com/api-reference/advanced-trade-api/rest-api/data-api/get-api-key-permissions)).
- **Kraken** has no call that reports a key's permissions, so the sync makes two calls a query-only key is
  refused, and passes only on `EGeneral:Permission denied` to both ([errors](https://docs.kraken.com/api/docs/guides/spot-errors)).
  First `WithdrawMethods`, a read that needs Withdraw
  ([withdrawal methods](https://docs.kraken.com/api-reference/funding/get-withdrawal-methods)). Then, only
  if that was refused, `AddOrder` with `validate=true`, which Kraken checks and never trades, for a volume
  of 0 besides; it needs Create & modify orders ([add order](https://docs.kraken.com/api-reference/trading/add-order)).
  Any other answer, an error or a result, stops the sync.

Neither check has been compared with a live answer yet: the first real sync does that.

**How a sync gets them.** `config/accounts.env` holds 1Password references, never values, and

    op run --env-file=config/accounts.env -- bin/rails accounts:sync

puts the values in that one process's environment for as long as it runs. It runs on the Mac for now:
the cloud cannot reach the exchanges.

## What comes next

1. **Transfers and conversions**: remaining v2 transactions (sends, receives, conversions) and
   Kraken's Ledgers deposits and withdrawals, into `transfers`.
2. **Transfers move lots.** A withdrawal from one exchange matched to a deposit on another (by
   `tx_hash`, else by coin, amount less fee and time) carries its lots across with their date and cost.
   An unmatched deposit is a lot of unknown cost that Satoshi can fill in.
3. **Dollar prices for coin-quoted fills and fees**, from Coinbase's public candles (no key), with the
   72-hour backfill work.
4. **A Desk widget**: open lots and realized gains with a FIFO / LIFO / HIFO toggle and unrealized gain
   at the live price, designed in Figma first.

## Buy and sell history in the Desk

Choose **History** in the app bar. Filter by exchange, Buy/Sell, or either currency; each page holds
50 records, newest first. All amounts stay exact decimal strings. A zero fee means the source
reported zero; a dash means it did not provide that field. The connection cards show the last
successful full import and any error. Previously saved rows remain readable during outages.

The desktop imports on launch and waits five minutes after each run before starting again. One
failed venue or source does not prevent the other from importing, and failures retry next cycle.
`bin/rails accounts:sync` performs the same import once for keys in its environment. Development web
servers do not start this private worker automatically. Keys for the installed app come from the
macOS Keychain entries described in [desktop.md](desktop.md#the-keys).

| History source | Saved fields | Displayed value |
| --- | --- | --- |
| Coinbase Advanced Trade / Kraken | Existing `Fill` fields and original response | Quantity × execution price before fees, calculated by Obelisk |
| Coinbase app `GET /v2/accounts/:id/transactions` | `id`, account id, `type`, `status`, signed `amount.amount` / `amount.currency`, `native_amount.amount` / `native_amount.currency`, `created_at`, original response | Magnitude of the reported native amount, in its reported currency |

The [Coinbase transaction API](https://docs.cdp.coinbase.com/coinbase-app/track-apis/transactions)
is read for every account, including zero balances. Only `buy` and `sell` records are imported here.
`advanced_trade_fill` is excluded because the Advanced importer already owns those fills; transfers
and conversions are separate future work. Regular transaction records do not supply a documented
execution price or fee, so those fields stay absent. The native amount is not treated as an executed
quote price, and these records do not enter the FIFO/LIFO/HIFO cost-basis engine.

[Pagination](https://docs.cdp.coinbase.com/coinbase-app/api-architecture/pagination) follows `next_uri`
until empty, with 100 records per page. The [v2 limit](https://docs.cdp.coinbase.com/coinbase-app/api-architecture/rate-limiting) is 10,000
requests per hour. Each v2 request waits 0.4 seconds (at most 9,000 per hour before cycle waits); the importer re-reads the
history each cycle so pending transactions can change status. Stable transaction IDs make repeats
idempotent. Fill imports advance a durable timestamp only after every page succeeds, so a retry of a
partly completed initial import still reads the older pages. Original signed amounts and messages remain in `account_transactions`; the UI displays
positive magnitudes with the explicit Buy/Sell side. No floats enter the pipeline.

`tradeHistory(venue:, side:, query:, page:, limit:)` exposes the same data via GraphQL: `entries`,
`total`, `currentPage`, `pages`, and `accounts`. The read-only union uses one count, one bounded page
query and one status query regardless of the number of records. Tests cover the source-to-GraphQL
path, repeated imports, partial failures, exact amounts, and page/filter behavior.
