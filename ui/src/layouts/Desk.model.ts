import { tradeHistoryView } from '../widgets/TradeHistory/TradeHistory.model';
import { historySample } from '../fixtures/history';
// The Desk layout (Figma: Layouts / Desk 1920, read-only): Coinbase Advanced's arrangement on a
// 12-column snap grid. Strip across the top, watchlist left, chart centre with compare and
// positions under it, book and trades right. Sizes are the grid's at 1920 × 1080.
//
// `expanded` names the widget that fills the Desk under the strip (its header's Expand); `menu` the
// widget whose menu is open (its More). Rails keeps both in the page's address (Desk::State).
import { markovView } from '../widgets/Markov/Markov.model';
import { markovSample } from '../fixtures/markov';
import { relativeMovementView } from '../widgets/RelativeMovement/RelativeMovement.model';
import { relativeRows } from '../fixtures/relative';
import { h } from '../view';
import { backfillProgressView, type BackfillProgressProps } from '../widgets/BackfillProgress/BackfillProgress.model';
import type { PanelChrome } from '../parts/Panel/Panel.model';
import { appBarView } from '../widgets/AppBar/AppBar.model';
import { marketStripView } from '../widgets/MarketStrip/MarketStrip.model';
import { watchlistView } from '../widgets/Watchlist/Watchlist.model';
import { priceChartView } from '../widgets/PriceChart/PriceChart.model';
import { marketCompareView } from '../widgets/MarketCompare/MarketCompare.model';
import { positionsBalancesView } from '../widgets/PositionsBalances/PositionsBalances.model';
import { orderBookView } from '../widgets/OrderBook/OrderBook.model';
import { recentTradesView } from '../widgets/RecentTrades/RecentTrades.model';
import { edgeLadderView } from '../widgets/EdgeLadder/EdgeLadder.model';
import { gapLogView } from '../widgets/GapLog/GapLog.model';
import { bookLeanView } from '../widgets/BookLean/BookLean.model';
import { book, compare, edgeRoutes, edgeVenues, gapHours, gaps, leads, leanRows, sampleCandles, strip, trades, watchlist } from '../fixtures/sample';

export type DeskWidget = 'watchlist' | 'chart' | 'compare' | 'account' | 'book' | 'trades' | 'edge' | 'gaps' | 'lean' | 'relative' | 'markov' | 'history';
export type DeskLayout = 'Desk' | 'Arbitrage' | 'Markov' | 'History';

export interface DeskProps {
  editing?: boolean;
  backfill?: BackfillProgressProps;
  expanded?: DeskWidget;
  menu?: DeskWidget;
  /** Desk, or Arbitrage: one coin across exchanges (the edge, its gaps, each book's lean). */
  layout?: DeskLayout;
}

const GAP = 8;
const SIDE_W = 300;
const RIGHT_W = 320;
const CENTRE_W = 1920 - GAP * 4 - SIDE_W - RIGHT_W;
const MAIN_H = 1080 - 48 - GAP - 52 - GAP * 2;
const CHART_H = 640;
const LOWER_H = MAIN_H - CHART_H - GAP;
const LOWER_W = (CENTRE_W - GAP) / 2;
const BOOK_H = 560;
const EDGE_H = 470;
const LEAN_H = 380;
/** An expanded widget: the Desk's width inside its gutters, the main area's height. */
const FULL = { width: 1920 - GAP * 2, height: MAIN_H };

export function deskView({ editing = false, expanded, menu, backfill, layout = 'Desk' }: DeskProps) {
  const markets = watchlist.map((row) => row.symbol);
  const chrome = (name: DeskWidget, size: { width: number; height: number }, offer: PanelChrome['menu'] = { linkable: true }) => ({
    ...(expanded === name ? FULL : size),
    expanded: expanded === name || undefined,
    menu: menu === name ? offer : undefined,
  });
  const widgets = {
    history: () => tradeHistoryView({...historySample, ...chrome('history', FULL, {})}),
    markov: () => markovView({ ...markovSample, ...chrome('markov', FULL, {}) }),
    watchlist: () => watchlistView({ rows: watchlist, selected: 'BTC-USD', ...chrome('watchlist', { width: SIDE_W, height: MAIN_H }) }),
    chart: () => priceChartView({ symbol: 'BTC-USD', candles: sampleCandles(), ...chrome('chart', { width: CENTRE_W, height: CHART_H }, { markets, linkable: true }) }),
    compare: () => marketCompareView({ series: compare, ...chrome('compare', { width: LOWER_W, height: LOWER_H }) }),
    relative: () => relativeMovementView({ rows: relativeRows, period: '6H', ...chrome('relative', { width: LOWER_W, height: LOWER_H }, {}) }),
    account: () => positionsBalancesView(chrome('account', { width: LOWER_W, height: LOWER_H }, {})),
    book: () => orderBookView({ ...book, ...chrome('book', { width: RIGHT_W, height: BOOK_H }, { markets, linkable: true }) }),
    edge: () => edgeLadderView({ symbol: 'PEARL', venues: edgeVenues, routes: edgeRoutes, ...chrome('edge', { width: CENTRE_W, height: EDGE_H }) }),
    gaps: () => gapLogView({ symbol: 'PEARL', gaps, hours: gapHours, ...chrome('gaps', { width: CENTRE_W, height: MAIN_H - EDGE_H - GAP }) }),
    lean: () => bookLeanView({ symbol: 'PEARL', rows: leanRows, leads, ...chrome('lean', { width: RIGHT_W, height: LEAN_H }) }),
    trades: () => recentTradesView({ symbol: 'BTC-USD', base: 'BTC', quote: 'USD', trades, ...chrome('trades', { width: RIGHT_W, height: MAIN_H - BOOK_H - GAP }, { markets, linkable: true }) }),
  };
  return h(
    'div',
    { class: 'ob-desk', 'data-editing': editing ? 'true' : undefined },
    appBarView({ layouts: ['Desk', 'Arbitrage', 'Markov', 'History'], layout, editing, backfill: backfill && backfillProgressView(backfill) }),
    h('div', { class: 'ob-desk__body' },
      marketStripView({ markets: strip }),
      h('div', { class: 'ob-desk__main' },
        expanded
          ? widgets[expanded]()
          : layout === 'History' ? widgets.history()
          : layout === 'Markov' ? widgets.markov()
          : layout === 'Arbitrage'
          ? [
            widgets.watchlist(),
            h('div', { class: 'ob-desk__column' }, widgets.edge(), widgets.gaps()),
            h('div', { class: 'ob-desk__column' }, widgets.lean(), orderBookView({ ...book, ...chrome('book', { width: RIGHT_W, height: MAIN_H - LEAN_H - GAP }, { markets, linkable: true }) })),
          ]
          : [
            widgets.watchlist(),
            h('div', { class: 'ob-desk__column' },
              widgets.chart(),
              h('div', { class: 'ob-desk__row' }, widgets.compare(), widgets.relative()),
            ),
            h('div', { class: 'ob-desk__column' }, widgets.book(), widgets.trades()),
          ],
      ),
    ),
  );
}
