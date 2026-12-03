# Arbitrage: one coin across exchanges

The Desk's Arbitrage layout (`/?layout=Arbitrage`) and the query API's `arbitrage(base:)` show one
coin on every exchange's dollar market side by side: where it is cheapest and dearest, whether a
trade between two of them would clear after fees at a given size, how often and how long the books
cross, and which book moves first. It is read-only: it shows the edge and trades nothing. It was built
to measure PEARL across Coinbase, Kraken and Gate for a week before anything trades (Notion, "Mission
2027", the arbitrage proposal).

Every figure on this page is **ours** (AGENTS.md, "Data pipelines"): worked out from the books,
tickers and quotes the feeds saved (`docs/feeds.md`), never read from an exchange.

## Dollars

A coin's dollar markets are its USD, USDC and USDT ones (`Arbitrage::DOLLARS`). A USDC or USDT book is
turned into USD at the mid of a watched `USDC-USD` or `USDT-USD` ticker no older than ten seconds
(`Arbitrage::Dollars`). Without one it is taken at par, and the Edge widget marks that venue `USDT≈`:
watch `USDT-USD` in the pair browser for a real rate. A book older than ten seconds
(`Arbitrage::FRESH`) is left out, so a feed that stalls drops out rather than showing a gap that is
not there.

## Fees

Each exchange's taker fee, in basis points, is the person's to set in `config/fees.yml`
(`Arbitrage::Fees`). Coinbase and Kraken are 0 while Satoshi's promotional fee waiver lasts; Gate is
its published 0.2%; Crypto.com is blank. A blank fee is unknown, not zero: a route through that
exchange shows its gross edge and "fee not set" in place of its net edge.

## Edge (Edge ladder)

For each size ($1k, $5k, $25k, $100k: `Arbitrage::Ladder::SIZES`) and each ordered pair of exchanges:
buy that many dollars of the coin on the first, walking its asks level by level, then sell the same
coins on the second, walking its bids (`Arbitrage::Venue#buys`, `#sells`). Walking the book is what
makes the size matter: the top of book alone overstates every edge beyond its first level.

- **gross bp** = (what the sale brings − what the buy cost) / what the buy cost × 10,000.
- **net bp** = gross − the buy exchange's fee − the sell exchange's fee.
- A pair whose books run out before the size is filled has no route at that size ("too shallow").
- The route shown is the widest gross edge, crossed or not, so the ladder also shows how far apart
  the books sit when nothing is crossed.
- **Depth ±1%**: dollars bid and offered within 1% of each venue's mid.

The size tab is `edge-size` in the address (`$1k`, `$5k`, `$25k`, `$100k`).

## Gaps (Gap log)

A gap (`Dislocation`, table `dislocations`) is a time one exchange's bid stood above another's ask
for at least $1k, walked through both books. Each time `Tape::Writer` saves (once a second), it works
out every watched coin's crossed routes (`Dislocation.track!`):

- a route newly crossed opens a gap, with its gross edge and the deepest size (of the ladder's) that
  still crossed;
- a gap still crossed keeps its widest edge and the size at that edge;
- a gap no longer crossed, or whose books went stale, is closed.

At most one gap is open per coin and route (a partial unique index). The widget shows the last 24
hours, newest first, with how many opened each hour, the median time open and the widest. Net is the
widest edge less both fees as they are set now. The `gaps-filter` tab (`All`, `Net > 0`) keeps only
those that cleared fees.

## Lean (Book lean)

How each book leans near its top, within a band of its mid (`lean-band`: 10bp, 50bp, 1%):

- **imbalance** = (dollars bid − dollars offered) / both, from −1 (all asks) to +1 (all bids);
- **microprice** = the top of book weighted by the size on the other side, as basis points from the
  mid; positive leans up.

**Who moves first** (`Arbitrage::LeadLag`): from the last 15 minutes of each exchange's one-second
quotes (`quotes`), the change in log mid each second, and the Pearson correlation of each pair of
exchanges at lags from −5 to +5 seconds. The lag with the highest correlation names the leader. A
pair with fewer than 60 seconds of quotes is left out. It is a hint, not a rule: a high correlation at
lag 0 says they move together.

## Reading it from the query API

```graphql
{ arbitrage(base: "PEARL") {
    venues { exchange quote bid ask spreadBps bidDepth askDepth atPar }
    fees { exchange bps }
    routes(size: 5000) { buy sell grossBps netBps }
    ladder { size buy sell grossBps netBps }
    gaps(hours: 24) { buy sell openedAt closedAt peakBps netBps seconds peakSize }
    lean(band: "50bp") { exchange imbalance micropriceBps }
    leads { leader follower lagSeconds correlation } } }
```

Four statements however many venues and gaps: the dollar rates, the books, the gaps and the quotes
(`test/graphql/arbitrage_query_test.rb`).

## Not yet proved

- Whether the edge survives transfer. The gaps assume coins and dollars are already on both
  exchanges; moving PEARL to Coinbase takes 60 confirmations (about 3.2 hours). Pre-funding both sides
  is the plan, and its cost is not modelled here.
- Whether one second is fine enough. A gap that opens and closes between two saves is missed, and a
  gap's length is known to about a second.
- Whether taker fees alone are the cost: slippage beyond the saved 25 levels a side (Coinbase,
  Kraken) or 20 (Gate) is not seen, and a $100k route on a thin book will often show "too shallow".
