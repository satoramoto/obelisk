# The Desk

The root page (`/`, `DesksController`) is the Figma file's Desk 1920: the App Bar, the Market Strip,
the Watchlist, the Price Chart, Market Compare, Relative to BTC, the Order Book and
Recent Trades, at 1920 × 1080, zoomed to fit the window.

## How it is drawn

- Each widget is its Storybook model's twin in `app/ui` (`Widgets::PriceChart` and so on), held to
  `ui/goldens/parts.json` by `test/ui/goldens_test.rb`. The CSS is `ui/goldens/obelisk.css`, served
  as it is.
- What each widget shows is read by `Desk` (`app/models/desk.rb` and `app/models/desk/`), which
  gives each widget its props. The view holds no logic.
- The Price Chart's plot is TradingView's [Lightweight Charts](https://github.com/tradingview/lightweight-charts)
  (Apache-2.0, `vendor/javascript/lightweight-charts.js`, pinned in `config/importmap.rb`). The widget
  writes its candles into the markup (`data-price-chart-candles-value`, `[[time, open, high, low,
  close, volume]…]`, time in Unix seconds), and `price_chart_controller.js` draws them with
  `ui/src/live/price_chart.js`, the same module the Storybook mounts. Its colours and font are the
  Desk's tokens, read from the CSS, so dark and light follow the theme. TradingView's logo in the
  corner is the library's attribution and stays. Their full Charting Library (drawing tools, more
  indicators) needs a licence application, and is not used.

## How it stays live

The feeds process (`bin/feeds`) hears the exchanges in fibers and saves what changed once a second
(`docs/feeds.md`). The page asks for itself again every second (`refresh_controller.js`, opal's,
trimmed) and morphs what changed into place (Turbo's morph), so each widget takes new readings in
place. The chart's canvas is `data-turbo-permanent`, so the morph leaves it be; a new reading changes
its candles value, and the chart updates its last bars in place, keeping the person's zoom and
scroll. A new market or interval redraws it and fits every candle (the last 300, `Desk::Chart`). The page's ETag is the newest save, so a second with nothing new costs a 304.

A push from the feeds (Action Cable) is the step after, if it pays: the feeds and the web server are
separate processes and development's cable adapter is in-process only, so a push needs Solid Cable's
table or Postgres' NOTIFY first.

## The pair browser

The `+` beside the Watchlist's search opens the pair browser over the Desk (`browse=open`;
`Widgets::PairBrowser`, the Storybook's Pair Browser): every pair Coinbase, Kraken and Crypto.com list
(`PairCatalog`, read from `listings`, docs/feeds.md "Catalogs"), searched by code or name
(`browse-q`) and by quote (`browse-quote`: USD, USDC, USDT, EUR, BTC, All), at most 60 rows, watched
first. Each row names the venues that list the pair. Its Watch button is the Desk's one write:
`POST /watches?pair=SOL-USD` or `DELETE /watches/SOL-USD` (`WatchesController`), then a redraw. The
feeds subscribe within a few seconds, and the pair joins the Watchlist with its first ticker. Done
closes the browser.

## What the person picks

Everything picked lives in the page's address, so a refresh, a reload or a shared link draws the same
Desk (`Desk::State`; `desk_controller.js` only changes the address and asks for a redraw):

| Address | What |
| --- | --- |
| `group-amber=ETH-USD` (and cyan, violet, lime) | the market a link group follows. A Watchlist row sets its widget's group; a Market Strip item sets amber. |
| `chart-link=violet` | a widget's link group; clicking its dot cycles none, amber, cyan, violet, lime |
| `chart-symbol=SOL-USD` | a widget's own market while it is in none |
| `chart-interval=5m`, `book-venue=KR`, `compare-period=7D`, `account-account=Fills`, `watchlist-q=sol` | a widget's tabs and search |
| `expand=chart` | the widget that fills the Desk under the strip: its header's Expand (or the menu's); Restore, or Esc, puts it back |
| `layout=Arbitrage` | the App Bar's layout tab: the Desk, or Arbitrage (one coin across exchanges: Watchlist; Edge and Gaps; Lean and the Order Book; `docs/arbitrage.md`) |
| `edge-size=$25k`, `gaps-filter=Net > 0`, `lean-band=1%` | the Arbitrage widgets' tabs |
| `menu=chart` | the widget whose menu is open: its More, or its symbol chip. The menu picks the widget's market (as a Watchlist row does), sets its link group directly, and expands it. Any other click, or Esc, closes it |

The Watchlist, Chart, Order Book and Trades start in amber; Compare starts in cyan and draws its
group's market first. The Arbitrage widgets start in amber and show its market's coin (`PEARL-USD`
shows PEARL on every exchange's USD, USDC and USDT market).

## Figures that are ours

These are worked out here, not read from an exchange (AGENTS.md, "Data pipelines"):

- **A pair's candles** (Chart, Compare, sparklines): each minute is the mean of the exchanges' opens
  and closes, the highest high, the lowest low and the summed volume; a longer candle is built from
  those minutes (`PairCandles`).
- **24h change** (Strip, Watchlist, the book's last price): the latest ticker's last against the
  pair's first candle in the last 24 hours. A feed that has run for less than a day shows the change
  since it started. The exchanges' own 24h change is not saved yet.
- **Edge, Gaps and Lean** on the Arbitrage layout: all ours, as `docs/arbitrage.md` sets out.
- **Venue mix** under the book: each exchange's share of the size shown, rounded.

Recent Trades are the exchanges' own trades as sent (`trades`), merged newest
first; the ≥ $50k tab keeps those whose price × size is at least $50,000 (that product is ours).

## Relative to BTC

The lower row beside Market Compare shows watched Coinbase USD coins against BTC-USD, using the
same `RelativeMovement` model as GraphQL. BTC-USD must also be watched. The panel replaces the
unused Positions & Balances slot; it expands using its header, like the other widgets.

`relative-period=6H|24H|72H|7D` chooses the window (24H by default). Each row shows the change in
the coin/BTC ratio, its USD return over the same observed endpoints, beta, correlation, and the
fraction of possible minute returns actually observed. A positive ratio return means the coin
outperformed BTC even when both USD prices fell. Column headings explain the figures on hover.

Only closed, matched minutes are used. Each row carries its last matched close in UTC, stale data
is labeled, and unavailable estimates remain dashes. Coverage below 80% is highlighted to draw
attention to missing observations; that threshold is a display cue, not a statistical guarantee.
Hovering a row shows both observed endpoints. The Desk's ETag also advances each minute so stale
status updates even when the feeds stop saving. All figures are calculated by Obelisk; see
`docs/analytics.md` for the calculation and its limits.

## Left open

- The price grouping shows 0.01 and groups nothing; the Indicators tab does nothing.
- Times are UTC, as the app keeps them (the chart's axis too).
- The chart's candles are `PairCandles`, from the minute bars the feeds build, on SQLite and
  PostgreSQL alike. TimescaleDB's `trade_bars_1s/1m/1h` (`docs/timescale.md`) hold history only from
  2026-12-02; the chart moves to them once a few days have built up.
- Drag and resize in Edit layout, and saved layouts beyond the Desk.
## Markov layout

The App Bar's **Markov** tab (`layout=Markov`) opens the all-pairs relative matrix and a selected
pair's first-order transition view. Click any off-diagonal cell to select its row asset and column
benchmark. The diagonal is disabled; missing latest returns remain selectable so their history is
still inspectable. Controls are `markov-interval`, `markov-window`, `markov-band`, `markov-venue` and
`markov-quote`; selection uses `markov-asset` and `markov-benchmark`. All choices survive reloads.

The view composes the shared Panel, Tabs and VenueTag with reusable RelativeMatrix, TransitionMatrix
and StateTag parts. Sample counts, coverage, observed timestamps, and explicit missing slots accompany
every chain. `docs/analytics.md` names the source, calculation and limitations. The existing Desk and
Arbitrage layouts remain available from the same header.

Open **How to use and read this** above the matrix for a walkthrough of the controls, row-versus-column
movement, state bands, transition probabilities and coverage. It includes worked examples and explains
why missing data and small sample counts matter. `markov-guide=open` keeps the guide expanded across
live refreshes, control changes and reloads; clicking the heading again closes it.
