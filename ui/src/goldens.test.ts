// The goldens: each part and widget written as HTML from its model on fixed sample data, and the
// CSS they need as one file. When Rails draws these parts (app/helpers), its tests compare its
// markup with goldens/parts.json, as opal's plane does with its own. `npm run goldens` rewrites
// them; this test fails when they are stale.
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { renderHtml } from './view/html';
import type { Node } from './view';
import { tokensCss } from './tokens/tokens';
import { panelHeaderView } from './parts/PanelHeader/PanelHeader.model';
import { changeBadgeView } from './parts/ChangeBadge/ChangeBadge.model';
import { tabsView } from './parts/Tabs/Tabs.model';
import { venueTagView } from './parts/VenueTag/VenueTag.model';
import { tickerItemView } from './parts/TickerItem/TickerItem.model';
import { sparklineView } from './parts/Sparkline/Sparkline.model';
import { watchlistRowView } from './parts/WatchlistRow/WatchlistRow.model';
import { bookRowView } from './parts/BookRow/BookRow.model';
import { tradeRowView } from './parts/TradeRow/TradeRow.model';
import { priceChartView } from './widgets/PriceChart/PriceChart.model';
import { orderBookView } from './widgets/OrderBook/OrderBook.model';
import { watchlistView } from './widgets/Watchlist/Watchlist.model';
import { recentTradesView } from './widgets/RecentTrades/RecentTrades.model';
import { marketStripView } from './widgets/MarketStrip/MarketStrip.model';
import { marketCompareView } from './widgets/MarketCompare/MarketCompare.model';
import { positionsBalancesView } from './widgets/PositionsBalances/PositionsBalances.model';
import { orderTicketView } from './widgets/OrderTicket/OrderTicket.model';
import { appBarView } from './widgets/AppBar/AppBar.model';
import { pairBrowserView } from './widgets/PairBrowser/PairBrowser.model';
import { edgeLadderView } from './widgets/EdgeLadder/EdgeLadder.model';
import { gapLogView } from './widgets/GapLog/GapLog.model';
import { bookLeanView } from './widgets/BookLean/BookLean.model';
import { book, compare, edgeRoutes, edgeVenues, gapHours, gaps, leads, leanRows, pairs, sampleCandles, strip, trades, watchlist } from './fixtures/sample';

import { relativeMovementView } from './widgets/RelativeMovement/RelativeMovement.model';
import { relativeRows, relativeMissing } from './fixtures/relative';

import { markovView } from './widgets/Markov/Markov.model';
import { relativeMatrixView } from './parts/RelativeMatrix/RelativeMatrix.model';
import { transitionMatrixView } from './parts/TransitionMatrix/TransitionMatrix.model';
import { stateTagView } from './parts/StateTag/StateTag.model';
import { markovSample, emptyChain, emptyTransitionRows, transitionRows, missingMatrix } from './fixtures/markov';

import { tradeHistoryView } from './widgets/TradeHistory/TradeHistory.model';
import { historySample, historyDisconnected } from './fixtures/history';

const here = dirname(fileURLToPath(import.meta.url));

// Each case is a view and the props it is drawn with. Rails's test (test/helpers/parts_helper_test.rb)
// draws the same props, read from goldens/props.json, and compares its markup with parts.json.
const CASES: Record<string, [(props: any) => Node, object]> = {
  'TradeHistory:populated': [tradeHistoryView, historySample],
  'TradeHistory:disconnected': [tradeHistoryView, {...historySample, rows:[], accounts:historyDisconnected}],
  'TradeHistory:error': [tradeHistoryView, {...historySample, accounts:[{...historySample.accounts[0], state:'failed',error:'Request failed; retrying next cycle.'}],page:2,pages:3,total:123}],
  'OrderBook:empty': [orderBookView, {...book, asks:[], bids:[], last:null, mix:undefined}],
  'OrderBook:one-sided': [orderBookView, {...book, asks:[], mix:undefined}],
  'PriceChart:empty': [priceChartView, {symbol:'BTC-USD', candles:[], empty:'No trades saved for this market yet.'}],
  'RecentTrades:empty': [recentTradesView, {symbol:'BTC-USD', base:'BTC', quote:'USD', trades:[], empty:'No trades in the last 15 minutes.'}],
  'Markov:populated': [markovView, markovSample],
  'Markov:guide': [markovView, {...markovSample, guideOpen:true}],
  'Markov:missing': [markovView, {...markovSample, chain:emptyChain,matrix:missingMatrix}],
  'Markov:empty': [markovView, {...markovSample, symbols:[],matrix:[],asset:null,benchmark:null,chain:null}],
  'Markov:invalid': [markovView, {...markovSample,asset:'BTC-USD',benchmark:'BTC-USD',chain:null}],
  'RelativeMatrix:populated': [relativeMatrixView, {symbols:markovSample.symbols,matrix:markovSample.matrix,asset:markovSample.asset,benchmark:markovSample.benchmark}],
  'TransitionMatrix:observed': [transitionMatrixView,{rows:transitionRows,current:'underperforming'}],
  'TransitionMatrix:missing': [transitionMatrixView,{rows:emptyTransitionRows}],
  'StateTag:tracking': [stateTagView,{state:'tracking'}],
  'StateTag:outperforming': [stateTagView,{state:'outperforming'}],
  'StateTag:underperforming': [stateTagView,{state:'underperforming'}],
  'StateTag:missing': [stateTagView,{state:null}],
  'AppBar:offline': [appBarView,{layouts:['Desk','Arbitrage','Markov'],layout:'Markov',connected:[]}],

  'RelativeMovement:BTC': [relativeMovementView, { rows: relativeRows, period: '6H' }],
  'RelativeMovement:missing': [relativeMovementView, { rows: relativeMissing }],
  'RelativeMovement:empty': [relativeMovementView, { rows: [] }],
  'PanelHeader:linked': [panelHeaderView, { title: 'Order Book', symbol: 'BTC-USD', link: 'amber' }],
  'PanelHeader:unlinked': [panelHeaderView, { title: 'Positions & Balances' }],
  'PanelHeader:expanded-menu': [panelHeaderView, { title: 'Chart', symbol: 'ETH-USD', link: 'cyan', expanded: true, menu: { markets: ['BTC-USD', 'ETH-USD'], linkable: true } }],
  'ChangeBadge:up': [changeBadgeView, { change: 2.41 }],
  'ChangeBadge:down': [changeBadgeView, { change: -3.12 }],
  'Tabs:interval': [tabsView, { tabs: ['1m', '1H', '1D'], active: '1H', label: 'Interval' }],
  'VenueTag:CDC': [venueTagView, { venue: 'CDC' }],
  'TickerItem:down': [tickerItemView, { symbol: 'SOL-USD', last: 212.84, change: -3.12 }],
  'Sparkline:up': [sparklineView, { points: [1, 3, 2, 5, 4, 6] }],
  'WatchlistRow:selected': [watchlistRowView, { ...watchlist[0], selected: true }],
  'BookRow:ask': [bookRowView, { side: 'ask', price: 97413, size: 0.05, total: 0.05, depth: 0.0056 }],
  'TradeRow:large-buy': [tradeRowView, { side: 'buy', price: 97412, size: 2.5022, venue: 'CDC', time: '15:30:27', large: true }],
  'PriceChart:BTC-USD-1H': [priceChartView, { symbol: 'BTC-USD', candles: sampleCandles() }],
  'OrderBook:aggregated': [orderBookView, book],
  'Watchlist:favorites': [watchlistView, { rows: watchlist, selected: 'BTC-USD' }],
  'RecentTrades:all': [recentTradesView, { symbol: 'BTC-USD', base: 'BTC', quote: 'USD', trades }],
  'MarketStrip:live': [marketStripView, { markets: strip }],
  'MarketCompare:24H': [marketCompareView, { series: compare }],
  'PositionsBalances:read-only': [positionsBalancesView, {}],
  'PositionsBalances:expanded': [positionsBalancesView, { width: 1904, height: 956, expanded: true, menu: {} }],
  'OrderTicket:reserved': [orderTicketView, { symbol: 'BTC-USD', base: 'BTC', quote: 'USD', last: 97412.5 }],
  'AppBar:live': [appBarView, { layouts: ['Desk', 'Compare', 'Majors 4-up'], layout: 'Desk' }],
  'PairBrowser:searching': [pairBrowserView, { rows: pairs, query: 'sol', note: '3 of 2,431 pairs' }],
  'VenueTag:GT': [venueTagView, { venue: 'GT' }],
  'EdgeLadder:PEARL': [edgeLadderView, { symbol: 'PEARL', venues: edgeVenues, routes: edgeRoutes }],
  'EdgeLadder:par-and-shallow': [edgeLadderView, { symbol: 'PEARL', venues: [{ ...edgeVenues[2], par: true }], routes: [], size: 100000 }],
  'GapLog:PEARL': [gapLogView, { symbol: 'PEARL', gaps, hours: gapHours }],
  'GapLog:net-only-empty': [gapLogView, { symbol: 'PEARL', gaps: gaps.slice(4), hours: gapHours, filter: 'Net > 0' }],
  'BookLean:PEARL': [bookLeanView, { symbol: 'PEARL', rows: leanRows, leads }],
  'BookLean:no-leads': [bookLeanView, { symbol: 'PEARL', rows: [{ venue: 'CB', imbalance: null, micropriceBps: 0 }], leads: [], band: '1%' }],
};

/** styles.css with every @import written in place: the one stylesheet Rails serves. tokens.css is
 * taken from tokensCss() rather than the disk, so one `npm run goldens` writes both in step. */
function inlineCss(file: string): string {
  if (file.endsWith('/tokens/tokens.css')) return tokensCss();
  return readFileSync(file, 'utf8').replace(/^@import '([^']+)';$/gm, (_, path: string) => inlineCss(resolve(dirname(file), path)).trim());
}

describe('goldens', () => {
  it('tokens.css is written from tokens.json', async () => {
    await expect(tokensCss()).toMatchFileSnapshot('./tokens/tokens.css');
  });

  it('every part and widget, as HTML', async () => {
    const goldens = Object.fromEntries(Object.entries(CASES).map(([name, [view, props]]) => [name, renderHtml(view(props))]));
    await expect(JSON.stringify(goldens, null, 2) + '\n').toMatchFileSnapshot('../goldens/parts.json');
  });

  it('the props each case is drawn with, for Rails', async () => {
    const props = Object.fromEntries(Object.entries(CASES).map(([name, [, given]]) => [name, given]));
    await expect(JSON.stringify(props, null, 2) + '\n').toMatchFileSnapshot('../goldens/props.json');
  });

  it('their CSS, as one file', async () => {
    await expect(inlineCss(resolve(here, 'styles.css'))).toMatchFileSnapshot('../goldens/obelisk.css');
  });
});
