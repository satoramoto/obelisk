# Event-driven Ruby backtesting engine

Obelisk's backtesting engine replays saved quotes, trades, and prediction-contract resolutions in
strict chronological order, enforcing point-in-time isolation and the honest backtesting protocol in
`ARCHITECTURE.md` ("Statistical pitfalls and honest backtesting").

## Architecture

- **Persistence**: `BacktestRun`, `BacktestTrade`, and `BacktestEquityPoint` store runs, simulated
  fills/settlements, and equity snapshots using `ExactDecimal` (`BigDecimal` serialized as text).
- **Replay (`Backtest::Replay`)**: Streams `quotes`, `trades`, and `prediction_contracts` resolutions
  for the requested `market_ids` in bounded time chunks (`chunk_seconds`, default 3600s) so memory
  stays constant over long histories. Simultaneous events are ordered by `(at, priority, sort_id)`:
  quotes (`0`) precede trades (`1`), followed by resolutions (`2`).
- **Point-in-time context (`Backtest::Context`)**: Exposes only `now`, `cash`, `position(market_id)`,
  `average_cost(market_id)`, `latest_quote(market_id)`, `latest_trade(market_id)`, `buy`, and `sell`.
  It holds no reference to the replay stream or future rows, making look-ahead bias structurally
  impossible.
- **Simulated broker (`Backtest::Broker`)**: Uses `BigDecimal` for all cash, average-cost, fee, and
  realized-PnL math. Buys fill at the latest quote's `ask` and sells at `bid` (falling back to the
  latest trade price when no quote has arrived yet), with configurable adverse `slippage_bps`,
  optional `limit_price`, and venue taker fees from `config/fees.yml` (overridable via `fee_bps:`).
  Binary prediction markets settle open positions at `settlement_price` (`0` or `1`) with zero fee
  via a `"settle"` trade.
- **Metrics (`Backtest::Metrics`)**: Computes `net_pnl`, `total_return_pct`, annualized `sharpe`,
  `max_drawdown_pct`, `hit_rate`, `profit_factor`, `trades_count`, `winning_trades`, `losing_trades`,
  `total_fees`, and `final_equity`.

## Running a backtest

```ruby
run = Backtest.run(
  strategy: "momentum",
  market_ids: [ market.id ],
  from_at: 7.days.ago,
  to_at: Time.current,
  params: { lookback: 5, entry_return_pct: 0.5, exit_return_pct: -0.2, order_size: 1 },
  initial_cash: BigDecimal("10000"),
  slippage_bps: 5,
  fee_bps: 10
)
run.summary # => { "net_pnl" => "...", "sharpe" => ..., ... }
```

Built-in strategies registered in `Backtest.strategy(name)`:

- `"momentum"` (`Backtest::Strategies::Momentum`): point-in-time lookback return crossover on trades.
- `"prediction_threshold"` (`Backtest::Strategies::PredictionThreshold`): buys YES when `ask <= buy_below`
  and either holds to binary resolution or exits early when `bid >= take_profit_above`.

Custom strategies subclass `Backtest::Strategy`, implement `on_start`, `on_quote`, `on_trade`,
`on_resolution`, and/or `on_finish`, and register via `Backtest.register("name", MyStrategy)`.

## Walk-forward and placebo validation

Three-way time split (`dev`, `validation`, `holdout`) with optional embargo gap:

```ruby
split = Backtest::WalkForward.three_way(
  strategy: "momentum",
  market_ids: [ market.id ],
  from_at: from_at,
  to_at: to_at,
  ratios: [ 0.6, 0.2, 0.2 ],
  embargo_seconds: 3600
)
```

Rolling train/test walk-forward windows:

```ruby
wf = Backtest::WalkForward.rolling(
  strategy: "momentum",
  market_ids: [ market.id ],
  from_at: from_at,
  to_at: to_at,
  train_seconds: 7.days,
  test_seconds: 1.day,
  embargo_seconds: 1.hour
)
```

Placebo / null-distribution test (block-shuffled or circularly time-shifted replay):

```ruby
placebo = Backtest::Placebo.run(
  strategy: "momentum",
  market_ids: [ market.id ],
  from_at: from_at,
  to_at: to_at,
  iterations: 20,
  mode: :block_shuffle,
  seed: 42
)
placebo.beats_placebo # => true when real return and Sharpe beat the 95th percentile of null runs
```
