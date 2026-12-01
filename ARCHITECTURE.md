# Obelisk architecture: cross-asset signals and the what-if simulator

Status: design, 2026-12-01. Nothing here is built yet. The working copy of this design is a [Claude Doc](https://claude.ai/artifact/61X92Xc9podcUw78gmkPE8); this file is the version of record in the repo.

## Summary

Build it, but as a **relative-value and regime monitor**, not a mispricing oracle. The useful core is: estimate how each coin "should" move given a small set of drivers (BTC, ETH, a crypto-sector basket, and a few macro series), then flag coins whose price has drifted unusually far from that expectation, and show which market regime we are in so those flags are read in context.

Recommended stack, in order of value:

1. **Factor model on returns** (beta to BTC, ETH, sector, and macro), with the residual as the core signal.
2. **Hidden Markov regime model** on a few market-wide features (risk-on, risk-off, crisis), used to condition everything else.
3. **Cointegration spreads** for the handful of pairs where a long-run tie is economically plausible (BTC vs ETH, an L1 vs its ecosystem tokens, wrapped or staked derivatives vs their underlying).
4. **Discrete Markov transition matrices** as an explanatory layer in the UI ("when gold has a down week, this coin usually..."), not as the primary signal.

Candid verdict:

- **Strong:** regime detection, residual-to-factor tracking for liquid coins, and derivative-vs-underlying spreads. These are well-studied and work in crypto.
- **Untested, and first in line:** Satoshi's thesis that gold, oil and grain lead crypto through slow, indirect chains that few people trade. If any link here is a strong predictor, it is most likely one of these, at a lag of weeks and only in some regimes. It is cheap to test with free daily data, so it is the first study we run (see The cross-asset hypothesis).
- **Likely to fail as stated:** finding mispriced *new* coins from price co-movement. New coins have too little history, their prices are driven by supply unlocks, listings and narrative, and "cheap versus its peers" is the normal state of a coin that is about to go to zero. For new coins the honest product is a **risk and anomaly flag**, not a buy signal.

## The cross-asset hypothesis

Satoshi's thesis is that gold, oil and grain are the *most* likely sources of strong predictive power, precisely because they are only indirectly related to crypto. It has a real mechanism, it is the cheapest part of this design to test with free daily data, and so it goes first. My own prior leans sceptical, but the test below is built so the data decides, not the prior.

### The case for it

- **Slow transmission chains.** Oil and grain feed headline inflation, then inflation expectations, then central bank policy expectations, then real yields and dollar liquidity, then risk appetite, then crypto. Each step takes days to months, so the full chain could run for weeks. A same-day correlation misses this entirely, which is exactly why it could exist unexploited.
- **Nobody is standing in the gap.** Crypto-native traders watch crypto. Macro desks watch macro and mostly do not trade small coins. A signal that spans two communities is less crowded, and signals decay fastest where they are crowded.
- **Different information.** Commodity markets price physical shocks (weather, OPEC decisions, shipping, wars) that reach crypto only second-hand: miners' energy costs, inflation narratives, risk-off flows. Gold also competes directly with Bitcoin for the hard-money narrative.
- **Low correlation is the point.** If an external series moved tightly with crypto on the same day, it would already be in the price. Weak same-day correlation plus a real lagged effect is exactly the profile of an unexploited predictor.
- **It may only switch on in some regimes.** A link that is strong during inflation scares (2021 to 2022) or energy shocks (2022) and absent otherwise looks like noise when averaged over all time. Regime models are how you find it.

Concrete channels worth naming as hypotheses: energy prices to miner margins to miner selling; oil and grain to inflation expectations to rate expectations to crypto; food inflation in emerging markets to stablecoin and crypto demand there; gold momentum to the hard-money trade in BTC.

### The one real trap

Testing many unrelated series makes chance findings almost certain. Ten external series × 50 coins × 6 horizons × 3 regimes is 9,000 tests, and at a 5% threshold about 450 of them pass by luck. Unrelated series are especially exposed because there is no mechanism to filter by: anything that passes looks like a hidden link.

Slow horizons make it harder still. About 9 years of daily crypto history gives roughly 470 non-overlapping weeks and only about 110 non-overlapping months. A monthly-lag effect has to be large to be detectable at all.

### The test, designed so the data decides

1. **Write the hypotheses first.** Each channel becomes a specific claim with a sign and a lag window, written in the repo before any data is touched, for example "a 20-day WTI rise predicts lower 20-day BTC returns, mainly in the inflation regime". Group them into families: energy, metals, grains, plus rates and dollar as controls.
2. **Lead-lag at several horizons.** Predict crypto's forward return at 1, 5, 20 and 60 days from each external series' past return. Use non-overlapping samples, or Newey–West standard errors where windows overlap.
3. **Granger tests with controls.** In a VAR that already includes BTC, the dollar index, Nasdaq and the 10-year yield, ask whether gold or oil adds anything. If an effect vanishes once those controls are in, it was the shared risk-appetite factor, not a commodity signal. If it survives, that is the interesting result.
4. **Transfer entropy.** A model-free measure of information flowing from one series to another. It catches non-linear and threshold effects (only big oil moves matter), and it works directly on discretized Markov states. Significance comes from comparing against block-shuffled surrogate series.
5. **Regime-conditional effects.** Estimate each link separately within each filtered HMM regime, or with a Markov-switching VAR. Count every regime as additional tests.
6. **Event studies.** Take large external moves (an oil week beyond 2σ, a grain limit-up day) and trace crypto over the next 1 to 60 days, compared with matched random dates.
7. **Decoy series.** Run the identical pipeline on series with no plausible link: synthetic random walks with matching volatility, time-reversed copies of the real series, and an unrelated commodity or two. Real candidates must clearly beat the best decoy. This measures, from our own data, how good "pure luck" looks.

### Guards against chance findings

- **A held-out period.** The most recent 18 to 24 months are untouched until the end, and run once.
- **Corrections for many tests.** Benjamini–Hochberg within each family, a stricter bar across families, and Romano–Wolf where tests are correlated (they will be).
- **Consistency.** A real channel through risk appetite should show the same sign across sub-periods, across several coins and across venues. A link that only appears for one coin in one year is not a channel.
- **Magnitude, not just p-values.** Report the effect in percentage points of crypto return per 1σ external move, with confidence intervals.
- **Live tracking.** A survivor enters the app as a *candidate link* and is tracked read-only for 3 to 6 months before anything relies on it.

### External assets inside the Markov chains

- **Discrete chains with lags.** Use coarse states (down, flat, up) on weekly bars so the tables stay estimable: P(BTC state in week t+k | oil state in week t). That is 9 cells per pair per lag, which about 470 weekly observations can fill. Finer states or daily bars would leave most cells empty.
- **External assets as the regime drivers.** Fit an HMM whose observations include oil and gold momentum, inflation breakevens and the dollar. The hidden states become named macro regimes ("inflation scare", "easing", "risk-off"), and crypto's transition behaviour is estimated within each. This is the cleanest form of the chain: external assets move the regime, and the regime changes how crypto moves.
- **Markov-switching VAR.** The coefficients from lagged external returns to crypto returns are allowed to differ by regime, which directly tests "the link is only on in some regimes".

### External assets in the simulator

- Gold, oil, grain and the dollar are draggable rows, just like coins.
- Dragging oil +15% over four weeks shows three things: the same-bar response (probably small), the lagged response path over the following weeks from the VAR, and how the regime probabilities shift (for example, a higher chance of the inflation regime).
- The horizon control extends to 1 week, 1 month and 3 months for macro drags.
- Each external link carries a status badge from the test above: hypothesis, passed validation, passed holdout, or live-tracked. The simulator only uses links at "passed holdout" or above by default, with a toggle to preview candidates.

## How to model it

Use a factor model for the signal and a hidden Markov model for context; keep plain Markov chains as an explainer. Each approach below answers a different question, so they stack rather than compete.

### 1. Discretized Markov chains (the original idea)

Bin each asset's return over a fixed bar (say daily) into a few states, for example *down big / down / flat / up / up big* using rolling quantiles. Count transitions to get a matrix P where `P[i][j]` is the chance of moving from state i to state j.

The cross-asset version conditions one asset on another: P(coin state tomorrow | gold state today). With k states and a coin plus one driver that is k² × k cells, so 125 cells for k = 5. Two drivers gives 625 cells.

- **Good at:** readable, honest descriptions ("after a big BTC down day, SOL had a big down day 41% of the time").
- **Weak at:** almost everything else. Binning throws away magnitude, cell counts explode with each added driver, and daily crypto returns have very little memory, so most matrices come out close to "every row looks the same". That flat result is the finding, not a bug.
- **Verdict:** keep it as a UI explainer and a sanity check, not as the signal engine.

### 2. Hidden Markov regime models (the right use of Markov)

Instead of observable states, assume the market sits in one of 2 to 4 hidden regimes, each with its own mean, volatility and correlation structure. Fit on a few market-wide features: BTC return and realized volatility, average cross-coin correlation, funding rates, the dollar index and an equity index. Typical regimes that come out: calm risk-on, choppy, and stressed sell-off where correlations jump toward 1.

- **Good at:** telling you which world you are in. A coin 2σ below its expected path means something different in a crash regime (everything is dumped together) than in a calm one.
- **Weak at:** regimes are only clear in hindsight. The filtered (real-time) probability lags the smoothed one by days. Use only filtered probabilities in anything shown live or backtested.
- **Verdict:** recommended, as the context layer.

### 3. Factor models (recommended core)

Regress each coin's returns on a small set of factors over a rolling window:

```math
r_{i,t} = \alpha_i + \beta_{i,\mathrm{BTC}} r_{\mathrm{BTC},t} + \beta_{i,\mathrm{sector}} r_{\mathrm{sector},t} + \sum_k \gamma_{i,k} m_{k,t} + \varepsilon_{i,t}
```

m are macro factors (gold, oil, dollar index, Nasdaq, 10-year yield). The residual ε is the part of the move the market as a whole does not explain. Its cumulative sum is how far a coin has drifted from its peers.

- **Good at:** handling many assets at once, scaling to new coins with shrinkage (borrow betas from the sector until the coin has its own history), and producing a single interpretable number.
- **Weak at:** a residual is not a mispricing. It also captures real news (a hack, an unlock, a listing).
- **Verdict:** recommended as the core signal.

### 4. Cointegration (recommended for specific pairs)

Two prices are cointegrated when a fixed combination of them is stationary, so the spread pulls back to a mean. This is the classic basis for pairs trading. In crypto it holds for structurally linked pairs: wrapped or staked tokens vs their underlying (stETH vs ETH), the same asset on different venues, and sometimes BTC vs ETH over limited windows. It rarely holds between crypto and commodities.

- **Verdict:** the most trustworthy "mispriced" signal you will get, but only for a short whitelist of pairs. Retest the relationship on a rolling basis because it breaks.

### 5. VAR and Granger causality

A vector autoregression models each series as a function of all series' recent lags. Granger causality asks whether gold's past helps predict BTC beyond BTC's own past.

- **Good at:** testing the original hypothesis directly ("does oil lead this coin?").
- **Weak at:** in practice you will find few stable lead-lag effects at daily frequency, and with dozens of coins you will find many false ones (see pitfalls). Prediction is not causation.
- **Verdict:** the main test bench for the cross-asset hypothesis, and the source of the simulator's lagged response paths for any external link that survives that test.

### Comparison

| Approach | Question it answers | Data needed | Works for new coins | Role in Obelisk |
| --- | --- | --- | --- | --- |
| Factor model + residual | Has this coin drifted from what its drivers imply? | \~90 days daily, or hourly | Yes, with shrinkage | Core signal |
| Hidden Markov regimes | Which market environment are we in? | Years of market-wide data | Not needed per coin | Context for every signal |
| Cointegration spread | Has a structurally linked pair diverged? | 6+ months | Only for derivatives of existing assets | High-trust signal on a whitelist |
| Discrete Markov chains | What usually happens next after X? | Years for stable cells | No | Explainer in the UI |
| VAR / Granger | Does X lead Y? | Years | No | Offline research |

## The what-if simulator

The simulator is buildable and worth building: drag one asset, and the others move to their expected values with honest uncertainty bands. It is the best interface for the whole analytics layer. What it will not reliably produce is a "super predictor" link, for reasons covered at the end of this section.

### What dragging means mathematically

Dragging coin A to a move of x is a **conditional query**: given that A moved x over this horizon, what is the distribution of every other asset's move? Three versions, from simplest to richest:

1. **Same-bar response (contemporaneous).** If returns are modelled as jointly distributed with covariance Σ, the expected move of the others given A is a regression on A:

```math
E[r_{\mathrm{others}} \mid r_A = x] = \Sigma_{\mathrm{others},A} \, \Sigma_{A,A}^{-1} \, x
```

The factor model already gives a well-behaved, shrunk Σ, so this is cheap enough to recompute on every drag event in the browser. Conditioning on two or more dragged assets works the same way with a matrix in place of a number.

2. **Response over time (impulse response).** A VAR fitted on the same factors gives how a shock to A today propagates over the next 1 to 10 bars. This is how the simulator shows "and then what". Expect most of the response to land in the same bar and decay fast; a long tail would be a red flag for overfitting.
3. **Regime-conditional.** Fit Σ and the VAR separately for each hidden Markov regime. Correlations in a sell-off are much higher than in calm markets, so the same 10% BTC drop implies very different moves for alts depending on the regime. The simulator defaults to the current filtered regime and lets the user switch.

**Fat tails matter.** A Gaussian model understates how tightly coins move together during crashes. For drags beyond about 2σ, switch to a t-copula or to the historical mode below, and say so in the UI.

### Two modes, shown side by side

- **Model mode:** the conditional mean and a 50% and 90% band from the regime-conditional model above.
- **History mode:** find past bars (same regime) where A moved within a band around x, and show what the others actually did, with the count. "Based on 23 similar days" is the most honest number on the screen.

When the two modes disagree, the disagreement is information: either the model is wrong in the tails or the history is too thin.

### Bayesian networks and causality

A Bayesian network learns a directed graph (BTC → SOL → SOL ecosystem tokens) and supports the same queries. It reads nicely and fits the "links in a chain" intuition. Two cautions:

- Structure learning on noisy, highly correlated returns is unstable. The learned arrows will flip between windows.
- Dragging is **observing**, not **intervening**. "Given BTC fell 10%, what did ETH do" is answerable. "If someone forced BTC down 10%, what would ETH do" is a causal question the data cannot answer without a causal model and assumptions. The UI copy should say "historically moves with", never "causes".

Recommendation: start with the regime-conditional factor model plus history mode. Add a learned graph later as a visual layer if it proves stable.

### Interaction design

- **Layout:** one row per asset: name, a horizontal move axis centred on 0%, and a bar or dot for the expected move with a shaded band for the range. Macro assets (gold, oil, grain, dollar) in their own group at the bottom.
- **Drag:** grab any row's handle to set its move. Dragged rows turn into the accent colour and get a lock icon. Shift-drag adds a second constraint.
- **Controls in the header:** horizon (same bar, 1 day, 1 week), regime (current, calm, stressed, or all), mode (model, history, both).
- **Evidence:** each row shows the sample count and a confidence dot. Rows with fewer than about 30 analog bars, or coins with under 90 days of history, are greyed and labelled "thin data".
- **Mispricing overlay:** a toggle shows each coin's actual recent move against what the model implied given the real moves of BTC and the macro set. That residual is the signal in the next section, so the simulator and the signal share one model.
- **Reset and share:** a reset button and a URL that encodes the scenario, so a scenario can be saved into a layout.

### How realistic is a "super predictor"?

Candidly: a price link that reliably predicts large moves *ahead of time* is very unlikely to exist in public daily price data, and if one appears in a backtest it is far more likely an artifact than a discovery. Reasons:

- **Most of the co-movement is same-bar.** When BTC drops, alts drop in the same hour, not the next day. Same-bar links explain moves but do not predict them, because you only see the driver's move when it is already in everyone else's price.
- **Real lead-lag is fast and taken.** There is genuine lead-lag in crypto (BTC on the largest venues leads small alts, perpetual futures lead spot) but it lives at seconds to minutes and is harvested by market makers with colocated servers. A read-only Rails app polling every few seconds will see it, not catch it.
- **Large moves are rare.** A coin might have 10 to 20 moves above 15% a year. A rule that "called" 8 of 12 sounds strong and is statistically close to nothing.
- **Search creates winners.** With 50 coins, 10 macro series, 5 lags and 3 regimes you test thousands of links. At a 5% false-positive rate, hundreds will look significant by chance, and the best of them will look spectacular.

Where real predictive edge for large moves more often lives is **outside price**: funding rates and open interest (crowded leverage before liquidation cascades), exchange inflows, token unlock schedules, listing announcements, and order-book depth. The simulator should be able to take these as inputs later, which a factor model supports.

### Telling a real link from an artifact

A candidate predictor counts as real only if it passes all of these:

1. **A mechanism stated before testing.** "Oil leads this coin because its miners' power costs track oil" is a hypothesis; "the scan found it" is not.
2. **Out-of-sample, walk-forward.** Discovered on data up to date T, tested only on data after T, with the model refit on the same schedule it would use live.
3. **Corrected for the search.** Count every link tried. Use a false discovery rate (Benjamini–Hochberg) on p-values, and the Deflated Sharpe Ratio for any trading rule.
4. **Enough independent events.** At least about 30 non-overlapping large moves in the test window, or the result is reported as anecdotal.
5. **Stable across sub-periods and regimes.** It should not hinge on one cycle (2021, say) or one crash.
6. **Placebo tests.** Shift the driver series by random amounts, or shuffle it within blocks. A real link should vanish; if the placebo also "works", the method is finding structure that is not there.
7. **Survives costs and timing.** Use the price you could actually have traded at, after fees and slippage, with the data's real publication time.

The simulator can surface candidate links, ranked by these checks, with a visible scorecard. That makes the dream feature into a disciplined research tool instead of a pattern generator.

## What "mispriced" means as a signal

"Mispriced" becomes three concrete, separately labelled scores. None of them says a coin is cheap; each says it has moved unusually far from a reference, and the user decides why.

| Signal | Definition | Typical threshold | Best for |
| --- | --- | --- | --- |
| Residual drift | Cumulative factor-model residual over 7 and 30 days, divided by its own rolling volatility (a z-score) | abs(z) > 2.5, sustained over 3+ bars | Liquid coins with 90+ days of history |
| Spread deviation | Cointegration spread from its rolling mean, as a z-score, plus estimated half-life of reversion | abs(z) > 2 and half-life under 10 days | Whitelisted linked pairs (stETH/ETH, cross-venue) |
| Regime surprise | Probability of this bar's joint move under the current regime's distribution is in the bottom 1% | Tail probability < 0.01 | Spotting when a coin breaks from the pack during calm markets |
| Cross-venue gap | Same pair priced differently on Coinbase, Kraken and Crypto.com, after fees | Gap > fees + 2 × typical spread | Data quality checks first, arbitrage second |

Each score ships with context the user needs to judge it:

- **Data age and depth:** days of history, average daily volume, and whether the coin's betas are its own or borrowed from its sector.
- **Known events:** listings, unlocks, hacks or exchange delistings in the window. A large residual with a matching event is news, not mispricing.
- **Regime:** the current filtered regime and its probability.

**New coins** get a different treatment. With under 90 days of data, show only a peer-relative view: the coin against its sector basket and against other coins at the same age since listing. Flag the typical new-listing patterns (sharp decline over the first weeks, large moves on unlock dates). This is an anomaly and risk display, and the UI should label it that way.

## Data sources and cadence

The crypto side is free from the three exchanges for live data, but their history is short; macro daily data is free from FRED, while intraday commodity futures cost money. Store 1-minute crypto bars, fit models on hourly and daily bars, and treat macro as daily. Details below are from memory and should be checked against each provider's current docs and terms before we build on them.

### Crypto

| Source | What we get | History | Cost | Use |
| --- | --- | --- | --- | --- |
| Coinbase Advanced Trade API | WebSocket ticker, level 2, trades, 5-min candles; REST candles (about 300 per request) | Several years for major pairs, via paging | Free, public endpoints | Live feed and backfill |
| Kraken API | WebSocket v2 ticker, book, trades; REST OHLC (only the most recent \~720 bars per interval) | Short via API; full history in Kraken's downloadable OHLCVT files | Free | Live feed; bulk history from the files |
| Crypto.com Exchange API | WebSocket ticker, book, trades; REST candlesticks | Limited | Free | Live feed |
| Kraken Futures, Coinbase International (public) | Funding rates, open interest, perpetual prices | Varies | Free | Leverage and crowding features |
| CoinGecko or CoinMetrics community | Daily prices, market cap, supply, listing dates | Long | Free tiers with rate limits | Universe metadata, new-coin age |
| Kaiko, Tardis.dev, CCData | Tick and order-book history across venues, derivatives | Long | Paid (roughly hundreds per month and up) | Only if research needs intraday history we cannot backfill |
| Token unlock calendars (e.g. Tokenomist) | Unlock dates and sizes | Forward-looking | Free view, paid API | Event context for residuals |

### Commodities and macro

| Series | Free source | Paid or better source | Cadence |
| --- | --- | --- | --- |
| Oil (WTI, Brent) | FRED (EIA spot, daily) | CME futures via Databento, or IBKR market data | Daily free; intraday paid |
| Gold | Gold ETF (GLD) daily closes from a free equities API; FRED no longer carries the LBMA price | COMEX futures via Databento or IBKR | Daily free; intraday paid |
| Grain (corn, wheat, soybeans) | USDA reports (weekly, monthly) | CBOT futures via Databento or IBKR | Futures needed for anything useful |
| US dollar index | FRED broad dollar index (daily) | ICE DXY futures | Daily |
| Equities (Nasdaq, S&P 500) | FRED (daily) | Polygon or IBKR | Daily free; intraday paid |
| 10-year yield, VIX | FRED (daily) | — | Daily |

If Satoshi already has an IBKR account, its API is likely the cheapest route to intraday futures for gold, oil and grain, at the cost of exchange data subscriptions.

### Cadence and alignment

- **Crypto trades 24/7; macro does not.** Daily joint models use one fixed cut (16:00 New York, the US close) and only weekdays where both sides have a fresh price. Weekend crypto moves are attributed to the Monday bar. Never forward-fill a stale macro price and treat it as a zero return.
- **Publication time, not observation time.** Macro and on-chain data must be stamped with when it became available, or backtests will leak the future.
- **Venue choice per coin.** Use the deepest of the three venues as the reference price and keep the others for cross-venue checks.
- **Universe.** Start with about 30 to 50 coins listed on at least two of the three venues, plus the 6 to 8 macro series above. That keeps the factor model and simulator well-conditioned.

## Statistical pitfalls and honest backtesting

The biggest risk is not a bad model; it is a convincing backtest of a bad model. Every item below has fooled professional quant teams, and crypto makes most of them worse.

| Pitfall | How it shows up here | Guard |
| --- | --- | --- |
| Spurious correlation | Two trending prices (BTC and gold in 2024, say) look tightly linked | Model returns, never price levels, except in a formal cointegration test |
| Non-stationarity | Betas and correlations from 2021 do not hold in 2026; regimes shift | Rolling windows (90 to 180 days), exponential weighting, HMM regimes, and monitoring of beta drift |
| Short histories | New coins have weeks of data; their betas are noise | Shrink new-coin betas toward the sector average; minimum 90 days before showing an own-model signal |
| Multiple testing | Thousands of coin × driver × lag × regime combinations | Log every hypothesis tried; Benjamini–Hochberg FDR; Deflated Sharpe Ratio; a held-out final test set touched once |
| Look-ahead bias | Smoothed HMM states, revised macro data, end-of-day prices used intraday, or the full-sample mean in a z-score | Only filtered regime probabilities; point-in-time data stamped by publication time; every statistic computed from data before the bar |
| Survivorship bias | Backtesting only coins that still exist and are listed today | Keep delisted coins and their last prices in the universe; record listing and delisting dates |
| Data errors | Bad ticks, exchange outages, wash trading on thin pairs | Cross-check the three venues; drop bars with zero volume or outlier gaps; minimum liquidity filter |
| Fat tails and tiny samples | A few crashes drive most results | Report results with and without the top 5 days; bootstrap confidence intervals by blocks |
| Costs and liquidity | Signal fires on coins too thin to trade at size | Model fees, spread and slippage by order size; signal only above a volume threshold |

### The backtest protocol

1. **Freeze the hypothesis list** before running anything, and write it in the repo alongside the code.
2. **Walk forward.** Refit on a fixed schedule (weekly) using only past data; score the next period; roll forward. Never fit once on the full history.
3. **Three-way split in time.** Development (oldest), validation (middle, used for tuning), and a final test year that is run once at the end. Results on that year are the ones we believe.
4. **Purge and embargo.** When labels look ahead ("did the coin revert within 10 days"), drop training samples whose label window overlaps the test window, and leave a gap.
5. **Placebo and null runs.** Repeat the whole pipeline with block-shuffled drivers and with randomly time-shifted drivers. The real result has to clearly beat the distribution of placebo results.
6. **Report what read-only users need:** hit rate, average move after a flag versus an unconditional baseline, number of independent flags, and results by regime. Trading metrics (Sharpe after costs) come in v2, when trading arrives.

If a signal fails this protocol, it stays in the UI only as a descriptive statistic, labelled as such.

## How it fits into Obelisk

Everything is Rails on Ruby 4, following Opal's pattern: fibers on an `async` reactor for all I/O, act in memory then record, and CPU-heavy model fits in their own process so they never block a reactor. There is no Python in the running system. Ruby's numerical libraries cover the linear algebra; the statistics on top are ours to write, and the gaps are listed below.

```mermaid
flowchart LR
  subgraph IO["Fibers (async reactor)"]
    S["Exchanges and macro<br/>Coinbase, Kraken, Crypto.com<br/>WebSocket + REST backfill<br/>FRED, futures (daily)"] --> I["Ingest reactor<br/>one fiber per venue socket<br/>in-memory bars, then record<br/>writer thread to Postgres"]
  end
  I --> D["Market store<br/>Postgres + TimescaleDB<br/>bars, events, universe<br/>point-in-time macro"]
  D -- hourly and nightly fits --> M["Model process (Ruby)<br/>Numo + LAPACK<br/>factor, HMM, VAR, tests<br/>own process, off the reactor"]
  M --> O["Model outputs<br/>versioned per model run<br/>covariance per regime<br/>z-scores, link scorecard"]
  O --> W["Obelisk widgets<br/>Mispricing scanner<br/>What-if simulator<br/>Regime strip"]
```

Fibers suit the feeds, which spend their time waiting on sockets. They do not help the fits, which are pure CPU and would stall a reactor, so the model process is separate and talks to the rest through Postgres and a Unix socket. The browser gets the latest regime covariance as JSON and does the simulator's drag math itself, so dragging never waits on the server.

### Components

- **Ingest reactor (`obelisk-feeds`):** one process, one `async` reactor, one fiber per venue WebSocket (Coinbase, Kraken, Crypto.com) plus fibers for REST backfill and the daily macro pulls. It keeps an in-memory book of the latest bars and quotes as unsaved models, normalizes symbols and quote currencies (pending the USD/USDT/USDC decision on the Figma cover), and streams changed bars to the other processes over a Unix socket. As in Opal, a single writer thread owns the write connection and records bars in batches with `upsert_all`, so a slow database delays the record, never the feed.
- **Store:** Postgres with TimescaleDB hypertables for bars; plain tables for the asset universe, listing dates, events (unlocks, listings, delistings) and point-in-time macro, stamped by publication time.
- **Model process (`obelisk-models`):** a long-running Ruby process on a schedule (hourly and nightly) that loads panels from Postgres into Numo arrays, runs the fits, and writes versioned results (`model_runs`, `factor_exposures`, `regime_states`, `regime_covariances`, `signals`, `link_candidates`). Independent fits (one per coin, one per hypothesis) run in parallel across a small pool of forked workers or Ractors, never on a reactor. It also keeps the live residual z-scores current between fits by applying the latest betas to bars streamed from the feeds.
- **Web (Rails):** reads the latest model run, broadcasts signal changes with Turbo Streams, and serves the simulator its covariance and analog data as JSON. A Stimulus controller does the conditional math in the browser (a 50 × 50 solve is instant).
- **Traceability:** every number on screen carries the model run id that produced it, so any flag can be reproduced from the same data and code.

### Numerics in Ruby: what exists and what we write

Ruby has solid array and linear-algebra foundations, but nothing like a full statistics library. Most of what this design needs is short, well-documented algorithms that sit on top of a linear solver, so writing them is a matter of days each, not months. The risk is correctness, not effort.

| Need | Ruby option | Status | Plan |
| --- | --- | --- | --- |
| N-dimensional arrays | `numo-narray` | Mature | Foundation for all model code |
| Linear algebra (solve, Cholesky, eigen, SVD) | `numo-linalg` on OpenBLAS/LAPACK | Mature | Use as is; check it builds cleanly on Ruby 4 first |
| Dataframes, joins, resampling | `polars-ruby` | Active | Panel building and time alignment |
| Probability distributions (t, F, chi-squared CDFs) | `numo-gsl` (GSL bindings) or write from the incomplete beta and gamma functions | Partial | Small wrapper module with tested functions |
| OLS, rolling OLS, Newey–West errors | None complete | Write | \~150 lines on `numo-linalg` |
| VAR, Granger tests, impulse responses | None | Write | OLS per equation plus F-tests; \~300 lines |
| Hidden Markov model (forward filter, Baum–Welch, Gaussian emissions) | None maintained | Write | \~300 lines; filtered probabilities only in live use |
| Markov-switching VAR (Hamilton filter + EM) | None | Write, later | The hardest piece; phase 4 at the earliest |
| Cointegration (ADF, Engle–Granger, Johansen) | None | Write | Needs MacKinnon critical-value tables ported as data |
| Transfer entropy | None | Write | Histogram counting on discretized states; simple |
| Multiple-testing (Benjamini–Hochberg, Romano–Wolf bootstrap) | None | Write | BH is a few lines; Romano–Wolf is a block bootstrap loop |
| Ledoit–Wolf covariance shrinkage, t-copula | None | Write | Closed-form shrinkage is short; copula sampling for tail mode |

How we keep it trustworthy:

- **Reference results as fixtures.** Each routine is tested against published worked examples and known datasets (textbook VAR and cointegration examples have published outputs), stored as fixtures in the repo.
- **Property tests.** Simulate data from a known process (a VAR with chosen coefficients, a two-state HMM) and check the code recovers the parameters within tolerance.
- **Keep the library separate.** The statistics live in their own namespace (`Obelisk::Stats`), with no Rails dependency, so they can be tested quickly in isolation and possibly published as a gem later.
- **Performance.** At 50 coins and daily or hourly bars, all fits are small matrices; Numo with OpenBLAS is fast enough. The only heavy loops are bootstraps and decoy runs, which parallelize across worker processes.

### Widgets that fit the Figma component set

All three follow the existing pattern: Panel Header plus body, a link-group colour that syncs the selected market, and a slot on the 12-column grid.

| Widget | Body | Link group behaviour | Default size |
| --- | --- | --- | --- |
| Mispricing scanner | Sortable table: asset, residual z (7d, 30d), spread z, regime surprise, data depth, event tag; z-scores in Geist Mono with a diverging colour bar | Clicking a row sets the linked market, so the chart and order book in the same group jump to it | 4 columns, tall |
| What-if simulator | Rows of assets on a shared move axis with expected move and 50% and 90% bands; drag handles; header controls for horizon, regime and mode; sample count per row | The linked market is pre-selected as the dragged asset | 6 columns, tall |
| Regime strip | A thin band over time coloured by filtered regime, with the current probability in the header | Shared by all widgets; no link group | 12 columns, short |

The scanner is the cheapest to build and most likely to be useful daily. The simulator is the flagship, and it should come second because it needs the regime model and the analog index to be trustworthy first.

## Plan and where it will likely fail

Build it in four phases, each of which is useful on its own and each of which tests a riskier part of the idea than the one before.

1. **Data foundation (with the v1 market views).** Ingest the three venues, store 1-minute bars, backfill history, add the daily macro and commodity series. Exit check: a clean, aligned daily panel for 30+ coins and 8+ external series covering as many years as the data allows.
2. **Cross-asset study (runs alongside phase 1's tail).** The pre-registered test from The cross-asset hypothesis: multi-horizon lead-lag, Granger with controls, transfer entropy, regime splits, event studies and decoys. It needs only daily data, so it can start as soon as the panel exists. Exit check: a written result per hypothesis family, including the honest "nothing survived" if that is what happens.
3. **Factor model and scanner.** Rolling betas, residual z-scores, cointegration on a whitelist, and the Mispricing scanner widget. Any external factor that survived phase 2 goes into the factor model. Exit check: walk-forward results showing whether flagged coins behave differently from unflagged ones, by regime.
4. **Regimes and the simulator.** Macro-driven HMM regimes, regime covariances, the lagged VAR paths, history-mode analogs, the Regime strip and the What-if simulator with draggable external assets. Exit check: model mode and history mode agree within their bands on held-out data.
5. **Wider link search, with the scorecard.** Extend the search to cross-coin lead-lag, funding and open interest, and any new external series, every candidate run through the same checks and decoys. Survivors are live-tracked for 3 to 6 months before the simulator relies on them.

### Where it is strong

- A regime-aware view of how coins move together is genuinely useful for reading the market, even with no predictive edge.
- Residual and spread z-scores are a fast, honest way to see which coins are behaving unusually today.
- The simulator is a strong learning and sanity tool, and makes the model's assumptions visible.

### Where it will likely fail

- **Gold, oil and grain** are the highest-upside bet and an open question. The likeliest way the test fails is not that the idea is wrong, but that a slow, regime-only effect is too rare to detect in about 110 independent months, or that it turns out to be the dollar and equities in disguise.
- **New coins** cannot be called mispriced from price data. The model can say "unusual"; it cannot say "cheap".
- **A super predictor** from public price links is unlikely. If one appears, assume it is an artifact until it has survived the full protocol and a few months of live, read-only tracking.

### Open questions for Satoshi

- Do you have an IBKR account with market data, which would make intraday gold, oil and grain futures cheap to add?
- Ruby's numerical gems (numo-linalg, numo-gsl) need native builds: is a quick check that they compile on Ruby 4 the right first task for the server track?
- Which coins form the starting universe, and do you want new listings tracked from day one even though they only get the risk view?
