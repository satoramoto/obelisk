# The engine: Obelisk's feeds in Rust

Status: first slice built, 2026-12-02. Satoshi chose the split the same day: Rails is the application
and the Desk on top, and a Rust engine reads the exchanges and, later, trades.

## Why Rust, and why this split

The engine is the part that touches money. It reads every price we keep now and will place every order
later, and it runs alone, headless, on fleet nodes picked for their connection and their place on the
map. Three things decide the language for that part:

1. **Money cannot be mixed up.** Price, Qty and Notional are different types (`engine/src/money.rs`):
   a price plus a quantity does not compile, a price times a quantity is a Notional, and every figure is
   an exact decimal read from the exchange's own string, never a float. An order's state, when there are
   orders, is an enum the compiler makes every `match` handle in full. Nothing returns an error by
   throwing; every step that can fail returns `Result`, so a failure is in the type and has to be
   handled where it happens.
2. **One file to ship.** `cargo build --release` makes one static binary with no runtime to install, so
   a fleet node needs that file and a database address, nothing else.
3. **Cost.** No garbage collector and no interpreter: a node can hear many markets on a small CPU.

Rails keeps everything else: the Desk, the query API, the watchlist and the catalogs, the database
schema and the analytics. The engine stays small, and Rails stays the place a person changes things.

## The boundary: the database

The engine and Rails never call each other. They meet in PostgreSQL with TimescaleDB, which both
already use (`docs/timescale.md`):

| Table | Written by | Read by |
| --- | --- | --- |
| `watches`, `listings` | Rails (the Desk's pair browser, the catalogs) | the engine, every 2 seconds |
| `markets` | both: the engine adds a row for each market a watch needs | Rails |
| `tickers`, `book_snapshots`, `candles`, `trades`, `quotes`, `feeds` | the engine, once a second | Rails: the Desk, GraphQL, the Timescale views |

Why a database and not an API between them:

- **Nothing new for Rails.** The Desk, GraphQL and every continuous aggregate read the same rows they
  read today. The first slice changes no Rails read.
- **Nodes anywhere.** A node only needs to reach the database, outbound. Nothing has to reach a node,
  so a node behind a home router or a phone's carrier works.
- **The schema is the contract, and it has one owner.** Rails migrations own every table. The engine
  writes columns that exist; CI proves it by running the engine's store tests against the schema Rails
  builds, on the same TimescaleDB image (`.github/workflows/ci.yml`, job `engine`). A migration that
  renames a column the engine writes fails CI on the pull request that does it.
- **Commands, later, are rows too.** When trading arrives, Rails writes an order intent row and
  `NOTIFY`s; the engine `LISTEN`s, checks it, sends it, and writes back each state change. Same shape,
  no new transport.

The engine needs PostgreSQL. SQLite stays for running the Rails app alone on a laptop with the Ruby
feeds, as today.

## Sharing types between Rust and Ruby

Satoshi asked whether the two languages can share types. They can, and where each type lives follows
the boundary:

- **Rows: the schema is the shared type.** Rails defines it in migrations; the engine's queries name
  each column and its SQL type (`engine/src/store.rs`), and CI runs them against that schema. A
  mismatch is a red build, not a surprise in production.
- **Messages that cross as JSON: Rust is the source.** Order intents and fills (and the book levels,
  if they grow beyond `[price, size]`) will be Rust structs that derive a JSON Schema
  (`schemars`), committed under `engine/schema/`. From it, CI generates the Ruby structs Rails reads and
  the TypeScript types the Storybook uses, and fails if a generated file is out of date. That lands with
  the first order intent; today the only JSON crossing is a book's `[price, size]` pairs.
- **Money crosses as decimal, never float.** Order and fill tables will use `numeric` columns, and JSON
  carries money as strings (`"96512.33"`). The market data tables that exist today use `float` for
  prices and sizes, which Rails chose before the engine. The engine keeps exact decimals in memory and
  turns them into floats in one place only, where it writes those columns (`store::float`). That is
  fine for watching; before trading, those columns move to `numeric` in a migration of their own.

Protobuf would be the choice if the two talked over the network. They do not, so it would be one more
tool for nothing.

## Packaging for fleet nodes

- **One binary, `obelisk-engine`,** built for `x86_64-unknown-linux-musl` and `aarch64-unknown-linux-musl`
  (servers, Raspberry Pis, phones under Termux) and `aarch64-apple-darwin` (the Mac). TLS is rustls
  with its own root certificates and the `ring` crypto provider, so the binary needs no OpenSSL on the
  node. rustls needs exactly one provider turned on; with none, the first `wss://` handshake panics
  (seen on the first live run, 2026-12-02), so `engine/tests/tls.rs` builds a client config to prove one
  is there.
- **Configured by environment only:**

  | Variable | Default | What |
  | --- | --- | --- |
  | `DATABASE_URL` | `postgres://obelisk:obelisk@localhost:5432/obelisk_development` | where to read the watchlist and write what is heard |
  | `OBELISK_EXCHANGES` | `coinbase` | the exchanges this node hears, comma separated |
  | `OBELISK_NODE` | the host name | this node's name, in its logs (and, later, in `feeds`) |

- **Placement, for now, is by hand:** a node is told which exchanges to hear. Next, a `nodes` table in
  Rails says which node hears which exchange, chosen by the round-trip time each node reports to each
  exchange, and a node reads its assignment the way it reads the watchlist. Two nodes may hear the same
  exchange for redundancy: trades are kept once (the unique index on market, trade id and time), and
  the latest ticker wins. `feeds` gains a `node` column when that happens, so each node's reading age is
  its own.
- **Releases:** CI will build the binaries for each target on each merge to main; publishing them as a GitHub release, and
  running them under systemd or Podman on a node, is a deploy, which waits for Satoshi.
- **The database over the internet** needs TLS on the PostgreSQL connection. The first slice connects
  without it, for localhost; TLS to holocron-1 comes with the first node that is not the database's
  own machine.

## Porting the Ruby feeds

The Ruby feeds (`bin/feeds`, `docs/feeds.md`) are the specification. The engine has the same shape,
one piece for each:

| Ruby | Rust | What |
| --- | --- | --- |
| `Exchange::Coinbase` | `engine/src/coinbase.rs` | subscribe messages, and each message read into ticks, book changes and trades; a skipped `sequence_num` is a gap |
| `Tick`, `BookChange`, `Print` | `engine/src/event.rs` | one shape for every exchange |
| `OrderBook` | `engine/src/book.rs` | levels by price; size 0 removes; optional depth trim |
| `Tape`, `Bar` | `engine/src/tape.rs` | latest tick, book and one-minute bars per market; `drain` once a second |
| `Feed::Stream` | `engine/src/stream.rs` | connect, subscribe, read, back off 1, 2, 4, 8, 15, 30 s; 45 s with no message is stale |
| `Feeds#follow`, `Watch.symbols_by_exchange` | `engine/src/stream.rs`, `store::watched_symbols` | the watchlist, read every 2 seconds; subscribe and unsubscribe on the open connection |
| `Tape::Writer`, each model's `record!` | `engine/src/store.rs` | one transaction a second, one statement a table, the same upserts |

What stays in Ruby: the catalogs (`Catalog`, `Listing`), because they are read every six hours and
Rails owns `listings`; the Timescale setup, hypertables and continuous aggregates, because Rails owns
the schema. The engine writes `trades` and `quotes`, and every view the bot reads (`trade_bars_*`,
`pair_quotes_1s`, `pair_spreads_1m`) fills in from them exactly as it does under the Ruby feeds.

Each figure comes from the same exchange field as in Ruby (`docs/feeds.md`), and the engine's tests read
the same saved messages (`test/fixtures/files/coinbase`), so the two are held to one source.

### Running both while the port is under way

`OBELISK_ENGINE=coinbase` tells the Ruby feeds that the engine hears Coinbase: `bin/feeds` then leaves
Coinbase out (it still reads Coinbase's catalog) and streams the rest. `bin/dev --engine` sets it,
builds the engine and runs it beside the web server and the Ruby feeds. Without the flag nothing
changes: the Desk runs on the Ruby feeds alone, on SQLite or PostgreSQL.

### Order of the port

1. **Coinbase into TimescaleDB** (this slice): tickers, books, one-minute candles, trades, quotes, feed
   state, following the watchlist.
2. Kraken, then Crypto.com, each with its saved messages. Then `bin/feeds` stops streaming, and the
   Ruby `Feed::Stream`, `Tape` and `Exchange::*#read` are deleted.
3. The R2 archive of every message as it arrived (`docs/adr/0001-database.md`), written by the engine.
4. TLS to the database, `nodes`, placement by latency, release binaries.
5. Trading: order intents as rows, `LISTEN`/`NOTIFY`, the `Order` state enum, `numeric` money columns,
   shared JSON Schema.
