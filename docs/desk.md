# The Desk

The root page (`/`, `DesksController`) is the Figma file's Desk 1920: the App Bar, the Market Strip,
the Watchlist, the Price Chart, Market Compare, Positions & Balances (a v2 slot), the Order Book and
Recent Trades, at 1920 × 1080, zoomed to fit the window.

## How it is drawn

- Each widget is its Storybook model's twin in `app/ui` (`Widgets::PriceChart` and so on), held to
  `ui/goldens/parts.json` by `test/ui/goldens_test.rb`. The CSS is `ui/goldens/obelisk.css`, served
  as it is.
- What each widget shows is read by `Desk` (`app/models/desk.rb` and `app/models/desk/`), which
  gives each widget its props. The view holds no logic.

## How it stays live

The feeds process (`bin/feeds`) hears the exchanges in fibers and saves what changed once a second
(`docs/feeds.md`). The page asks for itself again every second (`refresh_controller.js`, opal's,
trimmed) and morphs what changed into place (Turbo's morph), so each widget takes new readings in
place. The page's ETag is the newest save, so a second with nothing new costs a 304.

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

The Watchlist, Chart, Order Book and Trades start in amber; Compare starts in cyan and draws its
group's market first.

## Figures that are ours

These are worked out here, not read from an exchange (AGENTS.md, "Data pipelines"):

- **A pair's candles** (Chart, Compare, sparklines): each minute is the mean of the exchanges' opens
  and closes, the highest high, the lowest low and the summed volume; a longer candle is built from
  those minutes (`PairCandles`).
- **24h change** (Strip, Watchlist, the book's last price): the latest ticker's last against the
  pair's first candle in the last 24 hours. A feed that has run for less than a day shows the change
  since it started. The exchanges' own 24h change is not saved yet.
- **Venue mix** under the book: each exchange's share of the size shown, rounded.

Recent Trades are the exchanges' own trades as sent (`trades`, the last 15 minutes), merged newest
first; the ≥ $50k tab keeps those whose price × size is at least $50,000 (that product is ours).

## Left open

- The price grouping shows 0.01 and groups nothing; the Indicators tab does nothing.
- Times are UTC, as the app keeps them.
- Drag and resize in Edit layout, and saved layouts beyond the Desk.
