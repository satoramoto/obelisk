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
