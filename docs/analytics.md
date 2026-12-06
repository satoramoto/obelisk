# Where the analytics will live

The design is in `ARCHITECTURE.md` (factor models, Markov regimes, the what-if simulator, and the
cross-asset hypothesis with gold, oil and grain). Decided 2026-12-01: all of it in Ruby and Rails, no
Python. Relative movement is available through GraphQL. The broader factor models, regimes and
simulator remain in the design.

- **One price history for everything.** `candles` holds a bar a market an interval. A commodity is a
  `markets` row too, with `asset_class` `commodity` and its own `exchange` (the source it is read
  from), so the factor models read gold beside BTC with the same query.
- **One clock.** `PriceHistory` lines several markets' closes up on one clock (carrying a close
  forward over a quiet minute) and gives log returns. Daily series for the slow hypotheses are bars
  with `interval` 86400.
- **Models, not services** (AGENTS.md, "Logic lives in the models"). A fitted factor model, a regime
  or a candidate link is a model with a table when it is kept, and the statistics behind it a plain
  Ruby namespace under `app/models`.
- **Heavy fits in their own process,** as the feeds are, so a fit never slows a page or the feeds.

## Relative movement

The Desk's **Relative to BTC** panel shows these calculations beside Market Compare, with 6H, 24H,
72H and 7D windows, coverage and stale-data labels (`docs/desk.md`).

`relativeMovement` compares watched coins with a watched benchmark on the same exchange and in the
same quote currency. It defaults to Coinbase, BTC-USD, and the last 24 hours. The window accepts
1–168 hours. The first implementation reads the minute candles already stored by the feeds and
backfill. All figures are calculated by Obelisk.

```graphql
{
  relativeMovement(exchange: "coinbase", benchmark: "BTC-USD", hours: 72) {
    symbol status observedFrom observedTo coverage returnSamples trainingSamples
    assetReturnPct benchmarkReturnPct relativeReturnPct
    beta correlation latestAt latestReturnBps expectedReturnBps residualBps
  }
}
```

The percentage returns use the first and last closed minutes that both markets observed.
`relativeReturnPct` measures the change in the coin/benchmark price ratio. A positive value means the
coin outperformed the benchmark over those endpoints.

For the regression, both markets must have positive finite closes in two adjacent minutes.
Gaps contribute no return samples. `coverage` is the fraction of possible minute returns actually
observed, and the timestamps identify the endpoints available. An open minute is excluded.

With at least 60 earlier return samples, ordinary least squares fits an intercept and a beta to
minute log returns. `beta` gives the coin's sensitivity to the benchmark and `correlation` measures
their co-movement. The newest matched minute is held out of the fit. Its actual return minus the
fitted return is `residualBps`, in log-return basis points. The fitted value describes the historical
relationship conditional on that minute's observed benchmark move. Future predictive performance
still requires the validation described in `ARCHITECTURE.md`.

`status` is `insufficient_history` below 60 training samples, `constant_benchmark` when its returns
have zero variance, `stale` when the newest matched return ends before the requested window ends,
and `ready` otherwise. A constant coin can have beta zero and a null correlation. Missing history
has null estimates. The query reads markets and candles in two statements regardless of row count.
## All-pairs relative movement and Markov chains

The Desk's **Markov** layout compares every watched market on the selected venue and quote currency.
Choose 1m, 5m, 15m, 1H, 4H or 1D candles and a 24H, 7D or 30D window. Different exchanges and quote
currencies are kept separate; the matrix never silently treats USD, USDT and USDC as interchangeable.

`CandleReturns` reads `candles.close` from each exact UTC boundary's final minute (`opened_at + 60`).
The log return of a market is `log(close_t) - log(close_previous_boundary)`. A/B's relative log return
is `return_A - return_B`, multiplied by 10,000 for log-return basis points. This is the change in the
log price ratio, not the difference between two simple percentage returns. Reversing A/B to B/A negates
it. Only closed boundaries are used; a missing or nonpositive endpoint produces no return. Interior
missing minutes do not invalidate a longer close-to-close return when both boundary closes exist.

`PairMovement` shares one per-market return panel across comparisons. It reads markets and endpoint
candles in two statements. The latest all-pairs snapshot costs O(N²); the shared historical panel costs
O(N × T), and only requested pair chains cost O(T) each. The Desk caches its bounded summary for at
most 30 seconds. This is an on-demand analysis of saved candles, not a new background all-pairs archive.
GraphQL accepts windows of 1–720 hours; actual `from` and `to` are aligned UTC boundaries.

For each pair, `PairMovement::Chain` labels each observed return **underperforming** below the negative
band, **tracking** within the inclusive symmetric band, or **outperforming** above it. The default band
is ±10 log bp at every resolution; it is explicit, fixed, and does not use future volatility or fit
quantiles to the full sample. The UI also offers 0, 5, 25 and 50 bp.

The first-order matrix counts adjacent states only. Gaps break transitions; they are never filled as
tracking. Each cell probability is its count divided by the row's count; an unobserved row is null,
whereas an observed transition count of zero has probability zero. Counts and coverage are shown
beside the estimates. These are historical frequencies, not a validated forecast or a hidden-state
regime model. See [Markov transition estimation](https://faculty.washington.edu/yenchic/26A_stat516/Lec6_MC_Inf.html)
and the validation requirements in `ARCHITECTURE.md` before using them predictively.

```graphql
{
  pairMovement(exchange: "coinbase", quote: "USD", interval: "5m", hours: 168, thresholdBps: 10) {
    from to seconds symbols
    matrix { symbol cells { benchmark returnBps } }
    chain(asset: "ETH-USD", benchmark: "BTC-USD") {
      samples expectedSamples coverage transitions latestAt latestState stale
      rows { state count cells { state count probability } }
      timeline { at returnBps state }
      history { at returnBps state }
    }
  }
}
```

`timeline` is the last 120 regularly spaced slots, including null gaps; `history` is every observed
relative return in the requested window. Query different resolutions with GraphQL aliases. The Desk
shows the latest snapshot, a selected pair's transition matrix, its historical next-state frequencies,
and the recent state strip. A stale pair keeps its last observed timestamp; the snapshot does not
substitute stale returns for the latest candle.

Timescale rollups can replace the endpoint reader later without changing this interface. Sum aligned
per-market log returns only across complete contiguous data, or retain exact boundary closes, then
subtract to compare pairs. Re-bin the resulting returns for each resolution: averaging probabilities
or rolling up minute state labels does not produce an hourly chain. For a fixed resolution and band,
combine integer transition counts and normalize afterwards, preserving transitions across chunk
boundaries and recomputing affected neighbors when backfilled candles arrive.
