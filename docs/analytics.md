# Where the analytics will live

The design is in `ARCHITECTURE.md` (factor models, Markov regimes, the what-if simulator, and the
cross-asset hypothesis with gold, oil and grain). Decided 2026-12-01: all of it in Ruby and Rails, no
Python. Nothing of it is built yet; this page says where it plugs in.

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
