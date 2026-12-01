# ADR 0001: Where Obelisk keeps market data

Status: proposed, 2026-12-01; revised the same day for one shared instance, holocron-1. Satoshi decides; nothing is provisioned until they say so.

## Decision

1. **Hot set: PostgreSQL 17 with TimescaleDB on holocron-1, a Postgres instance shared with opal
   and substrate** (Satoshi, 2026-12-01: "one postgres instance with a few dbs for now"). Obelisk is
   one tenant, with its own role and databases, provisioned by OpenTofu in `satoramoto/infra`
   (`holocron-1/`); `obelisk-production/` there holds only what is Obelisk's alone, the archive
   bucket. See "One shared instance" below. Candles, trades and book snapshots
   become hypertables: compressed after a week, rolled up by continuous aggregates (1 minute to
   1 hour to 1 day), and raw ticks dropped by a retention policy once they are archived.
2. **Archive (system of record): every exchange message, as it arrived, gzipped NDJSON in Cloudflare
   R2,** one object per exchange per hour. This is AGENTS.md's "keep saved messages in the source's
   own shape" applied to all history: anything downstream can be rebuilt by replaying the archive
   through the real feed code. Ruby's standard library writes it; no new gem.
3. **Warehouse: none yet.** TimescaleDB holds years of candles and months of compressed trades on one
   box. When research needs fast scans over raw history that Postgres cannot serve, add
   **ClickHouse**, self-hosted on a second Hetzner box, reading the R2 archive directly.
4. **BigQuery: a research sandbox, optional, any time.** It loads the same R2 archive (NDJSON is a
   native load format) with no change to Obelisk. It is the cheapest way to learn BigQuery and GCP,
   and it never sits on the app's path.

Development keeps working as it does now: SQLite stays the default, and `OBELISK_DATABASE=postgres`
switches the app to PostgreSQL with TimescaleDB (`config/database.yml`, `compose.yaml`). CI runs the
tests on both.

## What we are storing

Obelisk watches 9 markets today (BTC, ETH and SOL on Coinbase, Kraken and Crypto.com) and will grow.
These are estimates to be replaced by measurements once the feeds run for a week:

| Data | Rate now | Size per year, raw | Notes |
| --- | --- | --- | --- |
| 1-minute candles | 13,000 rows a day | about 1 GB | Small forever; keep every row |
| Trades | roughly 0.5 to 2 million a day | 20 to 80 GB | Compresses 10 to 20 times in Timescale |
| Order book updates | several hundred a second | hundreds of GB | Archive only; keep periodic snapshots hot |
| External series (gold, oil, grain, rates) | a few thousand rows a day | under 1 GB | `docs/analytics.md`; daily and intraday bars |

Two very different shapes follow. The app reads **recent, narrow** data with low latency (the Desk:
the last hours of candles, the current book, a pair across venues). Research reads **long, wide**
history in bulk (years of daily and hourly bars across every market and external series, regime fits,
event studies). One engine does not have to do both well, but at this size one Postgres box does both
well enough for a long time.

## Options compared

### Plain PostgreSQL versus PostgreSQL with TimescaleDB

Satoshi's note: they used Timescale before "and didn't even really notice" they had it. That is the
point of it. It is a Postgres extension, not another database: the app, Active Record, backups,
`psql` and every Postgres tool stay the same, and it can be added or left unused per table.

| | Plain PostgreSQL | PostgreSQL + TimescaleDB |
| --- | --- | --- |
| Partitioning by time | Declarative partitions we create and drop ourselves (pg_partman or a job) | Hypertables chunk automatically |
| Storage for ticks | Row storage, about 100 bytes a trade with indexes | Columnar compression on old chunks, typically 90% or more smaller |
| Candle roll-ups | Materialized views refreshed in full, or our own job | Continuous aggregates refresh only what changed |
| Dropping old raw data | Our own job | `add_retention_policy`, one line |
| Time-bucket queries | `date_bin`, fine | `time_bucket`, gap filling, `first`/`last` |
| Risk | None new | One extension to keep in step with Postgres upgrades; compression and aggregates are under the Timescale License (free to run on our own servers, not to resell as a database service) |

Plain Postgres would work for a year. Timescale removes three jobs we would otherwise write and test
(partitioning, roll-ups, retention), and compression is what keeps trades on one box for years. It
costs nothing to start with: the extension is in the image, and a table becomes a hypertable only
when we say so. **Chosen: TimescaleDB.**

### The self-hosted alternatives

| | TimescaleDB | ClickHouse | QuestDB | SQLite (today) |
| --- | --- | --- | --- | --- |
| What it is | Postgres extension | Columnar analytics database | Time-series database, SQL plus ingest protocol | Embedded file |
| Fits Rails | Natively (Active Record, migrations, Solid Queue in the same server) | Through an adapter gem or HTTP; not the app's primary store | Postgres wire protocol, partial; not Active Record's primary store | Natively |
| Hot point reads and upserts (Desk) | Excellent | Poor at updates; eventual merges | Good for appends, weak at updates | Excellent, single writer |
| Scans over billions of rows | Good with compression | Best in class | Very good | Poor |
| Operations | One box, `pg_dump`/WAL backups everyone knows | A second system to run, tune and back up | A second system, smaller community | None |
| Verdict | **Hot set** | **Warehouse, when needed** | Credible ClickHouse alternative; smaller ecosystem | Laptop default until the switch |

ClickHouse over QuestDB for the warehouse: a larger community, it reads NDJSON and Parquet straight
from R2 with its `s3` table function, and it can write Parquet itself, so Obelisk never needs a
Parquet library in Ruby.

### ClickHouse versus BigQuery for the warehouse

| | ClickHouse on Hetzner | BigQuery |
| --- | --- | --- |
| Cost at our size | A box (a dedicated-vCPU server plus volume), whether used or not | Storage about $0.02 per GB-month; the first 1 TB of queries a month is free, then per TB scanned |
| Operations | Ours: upgrades, backups, disk | None |
| Latency | Milliseconds; can back live charts | Seconds; research only |
| Where it sits | Beside the app, same network and patterns | GCP: a new account, IAM, and egress from R2 (free on R2's side) |
| Learning | Another Linux service | What Satoshi wants to learn; GCP as the first hyperscaler |
| Lock-in | None; open source | Data loads out freely, SQL dialect is BigQuery's |

They are not exclusive, because both read the same archive. ClickHouse is the warehouse if the app
itself needs fast history (the what-if simulator over years of ticks). BigQuery is the better place
for bursty, one-person research, and to learn GCP, at near-zero cost. **Chosen: neither now; BigQuery
as an optional sandbox whenever Satoshi wants it, ClickHouse when the app needs it.**

### Where the archive lives

| | Cloudflare R2 | Hetzner Object Storage |
| --- | --- | --- |
| Egress | Free | Charged beyond the included allowance |
| In the infra repo already | Yes (`cassiopeia-production/r2.tf`, bucket and scoped token by OpenTofu) | No |
| Next to the database | No, over the internet | Yes, same provider |

R2: free egress matters because BigQuery and ClickHouse will both read the archive in bulk, and the
infra repo already creates R2 buckets with a bucket-scoped token. **Chosen: R2.**

## One shared instance

Satoshi chose one Postgres instance with a database per app for now, called holocron-1. Today only
Obelisk would use it: opal's plane is SQLite on edge-1 (moving it is its own project), and substrate
has no code yet. The instance is built so each tenant could move off later with a `pg_dump` of its
own databases.

| | holocron-1 |
| --- | --- |
| Server | Hetzner Cloud CCX13, edge-1's type: 2 dedicated vCPU, 8 GB RAM, 80 GB local disk, Ashburn |
| Data | A 100 GB Hetzner volume at `/mnt/pgdata`, delete-protected, grows in place |
| Cost | About $51 a month for the server (Hetzner's US price since 15 June 2026), plus the volume and IPv4; confirm in the console before ordering. A CCX23 (4 vCPU, 16 GB) is about $103 |
| Software | PostgreSQL 17 + TimescaleDB 2.32 in Docker Compose on the box, the image `compose.yaml` and CI run |
| Network | Private `10.2.0.0/16`, Postgres at `10.2.1.100`. No public Postgres port; SSH key-only, as edge-1 |
| Tenants | A role each, owning `<app>_production` and its Rails cache, queue and cable databases; no tenant can connect to another's |
| Limits | Connections: Obelisk 50, opal 100, substrate 30, of 200. Per-role statement timeout and `work_mem` |
| Backups | Nightly `pg_dump` of each database on its own, plus the roles; 7 days on the volume, 30 in R2 |

Why it does not starve opal: Obelisk writes once a second, one batched transaction from
`Tape::Writer` of a few hundred rows. Raw order-book traffic goes to the R2 archive, not to Postgres.
The heavy work is Timescale's background jobs (compression, aggregates), capped at 8 workers, and
research queries, which Obelisk's 5-minute statement timeout and connection cap bound. What one
tenant can still take from another is disk I/O and WAL; the Datadog Agent on the box shows it first.

Why not a dedicated (AX) server: Hetzner sells dedicated servers only in Germany and Finland, not
Ashburn. One would be cheaper per core and per GB of RAM, but about 90 ms from edge-1 and off its
private network. Cloud CCX in Ashburn is the choice while the apps run on edge-1.

When to split a tenant off: when its load needs a bigger box than the others want to pay for, or when
it needs a different upgrade or maintenance window from the rest (opal's control plane may).

## Consequences

- **A shared database box on Hetzner, holocron-1,** in Ashburn beside edge-1, on its own private
  network (`10.2.0.0/16`, clear of cassiopeia's `10.1` and scruple's `10.0`). SSH key-only, as on
  edge-1; no public Postgres port. Edge-1 joins the network to reach it; that is one more attachment on edge-1,
  made only with Satoshi's OK.
- **Postgres is not on edge-1.** Edge-1 carries opal's mining ingress; a growing database there would
  compete with it for disk and memory.
- **Postgres runs in Docker on the box** from the same TimescaleDB image as `compose.yaml` and CI, so
  development, CI and production run one version. The box starts it itself (`holocron-1/postgres/`
  in the infra repo): no one app's deploy owns a shared database.
- **The schema must work on both databases** while SQLite is the default. Found already: PostgreSQL
  has no equality operator for `json`, so `BookSnapshot.record!` now sets `updated_at` itself instead
  of letting Rails compare the columns. CI runs every test on both.
- **Timescale-only migrations wait for the switch.** Hypertables need the time column in every
  unique index, so `candles` loses its `id` primary key for `(market_id, interval, opened_at)`. That
  migration, the compression and retention policies, and the continuous aggregates land when
  Postgres becomes the default, with `schema_format = :sql`, since `schema.rb` cannot express them.
- **Backups:** nightly `pg_dump` of the app databases to R2, plus the archive itself, which can
  rebuild all market data. WAL archiving (pgBackRest) if losing up to a day of derived data ever
  matters; the archive makes it matter less.

## Order of work

1. This pull request: the ADR, the `OBELISK_DATABASE=postgres` switch, `compose.yaml`, CI on both.
2. `satoramoto/infra`: the `holocron-1` stack (the shared box, volume, network, Postgres, backups)
   and `obelisk-production` (the archive bucket). Reviewed, **not applied** until Satoshi says so.
3. The raw-message archive writer in `bin/feeds` (a third consumer beside the Tape), to local disk
   first, then R2.
4. Postgres the default; hypertables, compression, aggregates, retention.
5. When wanted: a BigQuery dataset loading the archive; later, ClickHouse if the app needs it.
