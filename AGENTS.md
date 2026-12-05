# How we work in obelisk

Obelisk watches crypto markets: one view that aggregates Coinbase, Kraken and Crypto.com (and Gate, for its USDT markets), read-only
first, a trading interface later. It follows the rules opal settled in its best-practice sessions
(opal: `AGENTS.md`), trimmed to what applies here. Where this page says nothing, opal's page decides.

## The stack

- **Rails 8.1 on Ruby 4.0.9** (`mise.toml`, `.ruby-version`), SQLite (PostgreSQL with TimescaleDB behind `OBELISK_DATABASE=postgres`, `docs/adr/0001-database.md`), Solid Queue, Cache and Cable:
  opal's plane's stack.
- **The engine is Rust** (`engine/`, `docs/engine.md`; Satoshi, 2026-12-02): the exchange feeds and, later,
  trading, as one headless binary for fleet nodes. Rails stays the application and the Desk on top; the
  two meet in PostgreSQL, and Rails' migrations own the schema. Money is typed (Price, Qty, Notional),
  exact decimals, and every step that can fail returns `Result`. The Ruby feeds run until it covers all
  three exchanges.
- **No Python, anywhere** (Satoshi, 2026-12-01). The analytics are Ruby too (`docs/analytics.md`).
- **Fibers for I/O.** A process that talks to the network runs one Async reactor and does its I/O in
  fibers, on the standard library's sockets; what it decides it decides in memory, and a thread of its
  own saves it, so no fiber waits on SQLite. `bin/feeds` is the model (`docs/feeds.md`).
- **The Storybook is `ui/`**: Obelisk's parts and widgets on sample data, before they are drawn by
  Rails (`ui/README.md`).

## Run it

    bin/setup          # gems, the database, then bin/dev
    bin/dev            # the web server and the feeds side by side; --no-feeds for the web alone
    bin/feeds          # the feeds alone
    bin/rails backfill:trades   # the last 72 hours of every watched market, from REST (docs/backfill.md)
    bin/history        # every trade back to each market's first, by id, for days (PostgreSQL; docs/history.md)
    bin/dev --engine   # with the Rust engine hearing Coinbase (PostgreSQL only; docs/engine.md)
    cd engine && cargo test   # the engine's tests
    bin/ci             # what CI runs: style, security, tests
    desktop/bin/build-rails   # Obelisk.app: Ruby and this app built to travel, then the Tauri shell (docs/desktop.md)

In the Claude desktop app, the Browser pane starts the app by name with `bin/preview`: `obelisk` is
`bin/dev --engine` on PostgreSQL (it brings the database up and prepares it), `obelisk-sqlite` is plain
`bin/dev`. The pane reads `.claude/launch.json` from the folder the session was opened in, so a session
opened above this repo needs the same entry in that folder's file, calling `obelisk/bin/preview`. Stop a
`bin/dev` you started in a terminal first, or two copies of the feeds run side by side.

The query API is `POST /graphql` (`app/graphql`): markets with tickers, a pair across exchanges with
its best bid and ask and the aggregated book, candles, each feed's state, the watchlist and the pair
catalog, and `costBasis`: Satoshi's lots and gains from their own fills under FIFO, LIFO or HIFO
(`docs/cost-basis.md`). On PostgreSQL a pair also has `signals`, `bars` and `spreads`: what TimescaleDB works out for a
trading bot (`docs/timescale.md`).

The Desk is `/` (http://127.0.0.1:3000 under `bin/dev`): every widget on what the feeds saved, kept
live by a morph each second (`docs/desk.md`). Its parts are the Storybook's twins in `app/ui`, held to
`ui/goldens` by `test/ui/goldens_test.rb`.

## Deploys

The target is edge-1, beside opal's plane. **Nothing is deployed without Satoshi saying so in the
thread** (2026-12-01); deploy config may land in a pull request, a deploy may not run.

The desktop app is not a deploy: it is released on every push to main that changes it, with no one to
approve it, and installed copies update themselves (Satoshi, 2026-12-05; `docs/desktop.md`, "Releases").
So what merges is what every installed Obelisk runs next.

## Pull requests merge themselves

Satoshi, 2026-12-01: auto-merge from the start. A pull request is opened ready, with auto-merge on,
and merges when CI passes. Run `bin/ci` before you push.

## Can it be simpler?

Before starting anything, ask whether it can be simpler. If it can, say how first.

## Data pipelines

Every feed ingests something that is the source of truth, and is built and tested to be exactly
right against it (opal's "Data pipelines"):

1. Name the source and the field for every figure we keep (`docs/feeds.md`).
2. Read the source's value; do not work one out. Where a figure is ours, say so where it is worked out
   and where it is shown.
3. Keep saved messages in the source's own shape, with only documented fields
   (`test/fixtures/files`).
4. Exactness tests go through the real code, from the message to the query API
   (`test/integration/feeds_truth_test.rb`).
5. A reading age for each feed (`feeds.last_message_at`); a drift figure once there is a second
   source.
6. Count what we send against the source's limits (`docs/feeds.md`, "Requests sent").

## Logic lives in the models

No service objects. What Obelisk knows and decides lives in `app/models`: Active Record models for
what has a table, plain Ruby models for what does not (`Tape`, `OrderBook`, `Pair`, `PriceHistory`,
`Exchange::Kraken`). A model that grows large is split into concerns it includes. Jobs, controllers,
processes and GraphQL types call models and hold no logic of their own.

## Reads live in the models

A model names its reads as scopes and everything else calls them. A row and what it points at are one
statement (`Market.with_ticker`). Nothing is read one row at a time. A list in the query API costs the
same statements for two rows or two thousand (`test/graphql`).

## Every read is GraphQL

A new read is a GraphQL field with a `description:` that gives its unit. No mutation until who may
write is decided; anything that spends money will be a preview and a confirm.

## Tests

Minitest, as Rails ships it. Model tests prove every rule; the truth test proves each pipeline end to
end; GraphQL tests prove shape and statement budget. Nothing reaches the network: exchanges are
answered with saved messages (`FakeSocket`), the clock is stood in for (`FakeClock`).

## Dependencies

Every dependency is a risk. Add no gem or package without a strong reason stated in the pull request;
prefer a few hundred lines we own and test. The WebSocket client is ours
(`WebSocketConnection`, about 200 lines) for that reason. No new framework without asking Satoshi
first.

## Where the rules come from

1. The Rails Guides and the framework's defaults.
2. The community Ruby and Rails style guides, as RuboCop enforces them (`.rubocop.yml`, copied from
   opal), not `rubocop-rails-omakase`.
3. Sandi Metz for how objects are shaped; Michael Feathers for how legacy code is changed.

## Checks only tighten

RuboCop, Brakeman and the tests run in `bin/ci` and in CI, and fail the build. Obelisk starts with no
offences, so there is no baseline to shrink: keep it at none. A Brakeman warning that must stay is in
`config/brakeman.ignore` with a note saying why.
