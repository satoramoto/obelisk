# ADR 0001: Where Obelisk keeps market data

Status: proposed, 2026-12-01; revised the same day for one shared instance, holocron-1, on Vultr, with PostgreSQL 18. Satoshi decides; nothing is provisioned until they say so.

## Decision

1. **Hot set: PostgreSQL 18 with TimescaleDB on holocron-1, a Postgres instance shared with opal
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
   **ClickHouse**, self-hosted on a second box beside holocron-1, reading the R2 archive directly.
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

| | ClickHouse, self-hosted | BigQuery |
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
| Provider | **Vultr**, region `ewr` (New Jersey), the Vultr region nearest edge-1 in Ashburn. Satoshi is moving off Hetzner after its 2026 price rises |
| Server | Optimized Cloud Compute, General Purpose: 2 dedicated vCPU, 8 GB RAM, 50 GB NVMe (edge-1's shape) |
| Data | A 100 GB NVMe block storage volume at `/mnt/pgdata`, protected from `destroy`, grows in place |
| Cost | About $60 a month for the instance and $10 for the volume, so about $70 a month; confirm in Vultr's console before ordering |
| Software | PostgreSQL 18 + TimescaleDB 2.32 in Docker Compose on the box, the image `compose.yaml` and CI run |
| Network | WireGuard `10.60.0.0/24` for tenants off Vultr (edge-1); Vultr VPC `10.2.0.0/24` for tenants on it. No public Postgres port; SSH key-only, as edge-1 |
| Tenants | A role each, owning `<app>_production` and its Rails cache, queue and cable databases; no tenant can connect to another's |
| Limits | Connections: Obelisk 50, opal 100, substrate 30, of 200. Per-role statement timeout and `work_mem` |
| Backups | Nightly `pg_dump` of each database on its own, plus the roles; 7 days on the volume, 30 in R2 |

Against the Hetzner draft (a CCX13 in Ashburn, about $51 a month plus about $6 for the volume) Vultr
costs roughly $13 a month more, buys distance from Hetzner's pricing, and puts the database in a
different provider from edge-1 until edge-1 moves too.

Why PostgreSQL 18 and not 19: 19.0 was released on 19 November 2026, but TimescaleDB has no build for
it yet (its images stop at `-pg18`). 18 is the newest major TimescaleDB supports. Move to 19 when a
TimescaleDB release supports it, with `pg_upgrade` or a dump and restore per database.

How edge-1 reaches it: edge-1 stays on Hetzner for now, and Hetzner's private networks do not reach
Vultr. The link is WireGuard, which edge-1 already runs for its operators: a second interface on
edge-1 (10.60.0.10) peers with holocron-1 (10.60.0.1), and holocron-1's firewall admits WireGuard
only from edge-1's address. Postgres then sees edge-1 as a private address, with passwords (SCRAM)
inside an encrypted tunnel; no certificates to manage. Ashburn to New Jersey is roughly 5 to 8 ms
round trip, against well under 1 ms on one provider's private network. That is harmless for
Obelisk, which writes one batch a second and reads in a few statements a page (AGENTS.md, "Reads
live in the models"); a chatty workload, such as opal's per-request queries, would feel it, which is
one more reason opal moves next to its database before it moves onto it. The alternatives were
Postgres on a public port with TLS and an address allow-list (simpler, but the database is on the
internet) or Tailscale (easier to add devices, but a third-party control plane in the path).

Why it does not starve opal: Obelisk writes once a second, one batched transaction from
`Tape::Writer` of a few hundred rows. Raw order-book traffic goes to the R2 archive, not to Postgres.
The heavy work is Timescale's background jobs (compression, aggregates), capped at 8 workers, and
research queries, which Obelisk's 5-minute statement timeout and connection cap bound. What one
tenant can still take from another is disk I/O and WAL; the Datadog Agent on the box shows it first.

When to split a tenant off: when its load needs a bigger box than the others want to pay for, or when
it needs a different upgrade or maintenance window from the rest (opal's control plane may).

When to split a tenant off: when its load needs a bigger box than the others want to pay for, or when
it needs a different upgrade or maintenance window from the rest (opal's control plane may).

## Consequences

- **A shared database box on Vultr, holocron-1,** in New Jersey, reached from edge-1 over WireGuard
  and from Vultr boxes over its VPC. SSH key-only, as on edge-1; no public Postgres port.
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
