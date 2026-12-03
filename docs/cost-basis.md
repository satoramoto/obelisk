# Cost basis: Satoshi's own fills, lots and gains

Status: design, 2026-12-03. The tables, the lot engine and the query are built (this page's first pull
request); the importers wait for Satoshi's read-only keys. Every figure here is ours, worked out from
the fills each exchange reports. None is read from an exchange, and none of it is tax advice.

## What it does

Satoshi trades on Coinbase, Kraken and Crypto.com. Obelisk pulls their own fills (every execution of
every order) and their deposits and withdrawals from each exchange's account API, keeps them as the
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

All three exchanges offer keys that can read history and do nothing else. Nothing below can place an
order or move money.

| | Fills | Deposits and withdrawals | Paging | Signing |
| --- | --- | --- | --- | --- |
| Coinbase | `GET /api/v3/brokerage/orders/historical/fills` (`entry_id`, `trade_id`, `order_id`, `product_id`, `side`, `price`, `size`, `commission`, `trade_time`) | `GET /v2/accounts/:id/transactions` (`send`, `receive`; also app `buy`, `sell`, `trade` that are not Advanced fills) | `cursor` | CDP key, ES256 JWT per request |
| Kraken | `POST /0/private/TradesHistory` (txid, `ordertxid`, `pair`, `time`, `type`, `price`, `vol`, `cost`, `fee`) | `POST /0/private/Ledgers`, `type` deposit / withdrawal | `with_cursor`, 100 a page; Ledgers 50 | API key + HMAC-SHA512, nonce |
| Crypto.com | `private/get-trades` (`trade_id`, `order_id`, `instrument_name`, `side`, `traded_price`, `traded_quantity`, `fees`, `fee_instrument_name`, `create_time_ns`) | `private/get-deposit-history`, `private/get-withdrawal-history` | time windows (default 1 day), 100 a call, nanosecond times; 1 call a second | API key + HMAC-SHA256 |

Sources: Coinbase [list fills](https://docs.cdp.coinbase.com/api-reference/advanced-trade-api/rest-api/orders/list-fills),
[key scopes](https://docs.cdp.coinbase.com/coinbase-app/advanced-trade-apis/rest-scopes),
[transactions](https://docs.cdp.coinbase.com/coinbase-app/track-apis/transactions); Kraken
[trades history](https://docs.kraken.com/api-reference/account-data/get-trades-history),
[ledgers](https://docs.kraken.com/api-reference/account-data/get-ledgers-info); Crypto.com
[Exchange API v1](https://exchange-docs.crypto.com/exchange/v1/rest-ws/index.html).

Things to know:

- **Coinbase has two histories.** Advanced Trade fills cover orders placed in Advanced. Buys, sells and
  converts in the Coinbase app, and every send and receive, are v2 transactions, read with the same
  view key, one account at a time.
- **Crypto.com's API is the Exchange, not the App.** Trades made in the Crypto.com App have no API;
  their history is the App's CSV export, which an importer can read the same way. The Exchange
  documents no limit on how far back `get-trades` reaches, but it pages by time window, so a full
  backfill walks back a day at a time.
- **Kraken** counts history calls against a slowly refilling budget, so a first sync of a few thousand
  trades takes a few minutes. One key per process, because Kraken's nonce must always go up.

## The keys (Satoshi does this)

Each key is **read-only** and lives only in 1Password. Obelisk never stores a key: not in the
repository, not in the database, not in Rails credentials.

**Coinbase.** At portal.cdp.coinbase.com, API Keys, Secret API Keys, Create API key. Under Advanced
settings: permissions **View** only (Trade and Transfer unticked), signature algorithm **ECDSA**
(Advanced Trade signs with ES256). Download the key file; it holds `name`
(`organizations/…/apiKeys/…`) and `privateKey` (a PEM). Save both in 1Password as
"Obelisk Coinbase (view)", fields `key_name` and `private_key`.

**Kraken.** Settings, Connections & API, Create API key. Tick only: Funds, **Query**; Orders and trades,
**Query open orders & trades** and **Query closed orders & trades**; Data, **Query ledger entries**.
Leave deposit, withdraw, create, modify and cancel unticked. Save as "Obelisk Kraken (read)", fields
`api_key` and `private_key`.

**Crypto.com.** On the Exchange (not the App), Settings, API Keys, Create. A new key is **Can Read** only;
leave it that way (no Can Trade, Can Transfer or Can Withdraw). The secret is shown once. Save as
"Obelisk Crypto.com (read)", fields `api_key` and `secret`.

An IP allowlist is optional on all three; it only helps once the sync runs from a fixed address.

**How a sync gets them.** `config/accounts.env`, committed with the importers, holds 1Password references, never values (the vault name is Satoshi's to pick):

    COINBASE_KEY_NAME="op://Obelisk/Obelisk Coinbase (view)/key_name"
    COINBASE_PRIVATE_KEY="op://Obelisk/Obelisk Coinbase (view)/private_key"
    KRAKEN_API_KEY="op://Obelisk/Obelisk Kraken (read)/api_key"
    ...

and `op run --env-file=config/accounts.env -- bin/rails accounts:sync` puts the values in that one
process's environment for as long as it runs. The sync runs on the Mac for now: the cloud cannot reach
the exchanges.

## What comes next

1. **Importers** (needs the keys): `Account::Coinbase`, `Account::Kraken`, `Account::CryptoCom` in
   `app/models/account/`, on the standard library (Net::HTTP and OpenSSL for the ES256 JWT, HMAC-SHA512
   and HMAC-SHA256), no new gems. Each keeps a high-water mark, so after the first full backfill a sync
   asks only for what is new. Tested on the documented response shapes in `test/fixtures/files`, as
   the feeds are. In Ruby, not the Rust engine: it is a few minutes of light requests a day, and Rails
   owns everything Satoshi changes. The signers move to the engine when trading does.
2. **Transfers move lots.** A withdrawal from one exchange matched to a deposit on another (by
   `tx_hash`, else by coin, amount less fee and time) carries its lots across with their date and cost.
   An unmatched deposit is a lot of unknown cost that Satoshi can fill in.
3. **Dollar prices for coin-quoted fills and fees**, from Coinbase's public candles (no key), with the
   72-hour backfill work.
4. **A Desk widget**: open lots and realized gains with a FIFO / LIFO / HIFO toggle and unrealized gain
   at the live price, designed in Figma first.
