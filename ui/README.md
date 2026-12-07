# Obelisk in Storybook

Obelisk's parts and widgets, drawn from the Figma file
([Obelisk v1](https://www.figma.com/design/At7BQnHOCxu2OsdHH2gMQD)) on sample data, before Rails
draws them. It follows opal's `plane/ui`: a part is designed here, then a Rails helper writes the
same markup, held to it by the goldens. Unlike opal it has no zen: the tokens are Obelisk's own,
read from the Figma variables. No Python anywhere.

```sh
npx -y npm@11 install     # npm 10's resolver trips over Storybook's peers; npm 11 does not
npm run storybook          # http://127.0.0.1:6047
npm test                   # every story in dark and light on a virtual DOM, the model tests, the goldens
npm run typecheck
npm run goldens            # rewrite the goldens after a deliberate markup or token change
```

## What is here

| | Where | What |
| --- | --- | --- |
| Tokens | `src/tokens/tokens.json` | The Figma Color collection (Dark and Light modes) and Dimension collection. `tokens.css` is written from it. Dark is the default; `data-theme="light"` on any ancestor switches. |
| Icons | `src/icons.ts` | The file's `Icon/*` set and the Obelisk mark, exported from Figma, in `currentColor`. |
| Parts | `src/parts/` | Panel (frame, toolbar, columns), Panel Header (link groups None, Amber, Cyan, Violet, Lime), Change Badge, Tabs, Venue Tag (CB, KR, CDC, GT), Ticker Item, Sparkline, Watchlist Row, Book Row, Trade Row, State Tag, Relative Matrix and Transition Matrix. |
| Widgets | `src/widgets/` | Price Chart, Order Book, Watchlist, Recent Trades, Market Strip, Market Compare, Relative to BTC, Markov chains, Positions & Balances (v2 slot), Order Ticket (v2 slot), App Bar, and the arbitrage widgets Edge Ladder, Gap Log and Book Lean (`docs/arbitrage.md`; drawn here first, not yet in Figma). |
| Layouts | `src/layouts/Desk.model.ts` | The Desk at 1920 × 1080, read-only and in Edit layout, and its Arbitrage layout (one coin across exchanges) and Markov layout (all pairs on one venue and quote). |
| Sample data | `src/fixtures/sample.ts` | The numbers the Figma widgets draw, with seeded series for candles, sparklines and compare lines. Not live data. |

## How a part is built

Each part is a model and its CSS, so it can be drawn by React here and by Rails later:

- `<Name>.model.ts`: its props and the view tree it draws (`h` from `src/view`), with no
  framework. Logic the part works out from its data (cumulative depth, the SMA, large prints,
  the compare range) lives here and is tested in `src/models.test.ts`.
- `<Name>.css`: on the tokens only (`--bg-*`, `--border-*`, `--text-*`, `--accent-*`,
  `--market-*`, `--link-*`, `--space-*`, `--radius-*`, `--font-sans`, `--font-mono`).
- `src/components.tsx`: each model as a React component for stories (`part(view)`).

## Goldens, for Rails

`src/goldens.test.ts` writes:

- `goldens/parts.json`: every part and widget as HTML, from fixed sample data.
- `goldens/props.json`: the props each of those cases is drawn with.
- `goldens/obelisk.css`: every part's CSS (tokens included) as one file.

Rails draws every part and widget with its twin in `app/ui` (`Parts::BookRow`, `Widgets::OrderBook`:
a class a model, on the same view-tree rules, in `Markup`). `test/ui/goldens_test.rb` draws each
case in `props.json` and must match `parts.json` character for character, and the app serves
`obelisk.css` straight from `goldens/`. So a change to a part here is `npm run goldens`, then the
same change to its twin, in one pull request. That is opal's `RIGGING.md` pattern.

## Left open

- Drag and resize in Edit layout are drawn as state only. Tab switching, search and link-group
  sync work in Rails (`docs/desk.md`).
- Market Compare is SVG drawn by the model at a given size. The Price Chart's plot is TradingView's
  Lightweight Charts (Apache-2.0): the model writes the candles into the markup and
  `src/live/price_chart.js` draws them, here (`live()` in `src/view/live.tsx`) and in Rails (its
  Stimulus controller). It is plain JavaScript so the importmap serves it as written. The story tests
  run on a virtual DOM with no canvas, so they check the markup and leave the canvas out.
- Open questions from the Figma cover still stand: USD, USDT and USDC normalization, whether
  Light mode ships, and the next widgets (Depth, Heatmap, Alerts).

## Component stories

The sidebar is **Foundations / Parts / Widgets / Layouts**, then the component, then its Docs page and
named scenarios. Each component has its own CSF file in `src/stories`; shared widgets compose the same
Panel, Tabs, VenueTag and other parts that Rails draws. The Markov layout adds reusable StateTag,
RelativeMatrix and TransitionMatrix parts. No new UI framework or dependency was introduced.

Follow the installed Storybook 10 conventions:

- Typed `Meta` with `component`, `args`, descriptions and useful `argTypes`; use `satisfies` and
  `StoryObj<typeof meta>` for new component stories. Controls should change the component being shown.
- `autodocs` creates the component's documentation. Use `happy-path`, `empty`, `error`, `edge-case`
  and `interaction` tags when they describe the scenario; do not fabricate an error state a part lacks.
- Separate normal, missing, zero, stale, sparse and invalid-input states when they have distinct behavior.
  Gallery stories may illustrate a token set, but a gallery is not a substitute for controllable states.
- Use `play`, `storybook/test`, accessible queries and `step` for behavior. The Markov selection harness
  supplies a deterministic missing-history response for a different pair; Rails still owns the real
  query and navigation. It makes no network calls and never presents fixture changes as live analysis.
- `stories.test.tsx` discovers every CSF file and uses portable `Story.run()` in both themes, including
  its play function. Do not wrap the entire run in React `act`: that defers rendering until after play.
  Browser accessibility scans remain necessary; virtual DOM tests do not measure layout or contrast.
- New Markov parts use `a11y.test: 'error'`; existing stories keep their existing setting until verified.
  `npm run build:storybook` also verifies the story index and generated docs compile.

References: [CSF](https://storybook.js.org/docs/10/api/csf),
[tags](https://storybook.js.org/docs/10/writing-stories/tags),
[Autodocs](https://storybook.js.org/docs/10/writing-docs/autodocs),
[interaction tests](https://storybook.js.org/docs/10/writing-tests/interaction-testing), and
[portable stories](https://storybook.js.org/docs/10/api/portable-stories/portable-stories-vitest).

The **Widgets / Trade History** stories cover Coinbase Advanced, regular Coinbase app purchases and
Kraken using fictional exact-decimal records. They include missing keys, empty history, importing,
partial connections, retained rows after errors, pending purchases, narrow layouts and filter/paging
interaction tests. **Layouts / Desk / History** shows the full layout.
