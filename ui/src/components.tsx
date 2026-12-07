// The parts and widgets as React components, for stories. Each draws its model's view tree;
// the markup is the model's, so Rails can write the same from the goldens.
import { part } from './view/part';
import { live } from './view/live';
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

export const PanelHeader = part(panelHeaderView, 'PanelHeader');
export const ChangeBadge = part(changeBadgeView, 'ChangeBadge');
export const Tabs = part(tabsView, 'Tabs');
export const VenueTag = part(venueTagView, 'VenueTag');
export const TickerItem = part(tickerItemView, 'TickerItem');
export const Sparkline = part(sparklineView, 'Sparkline');
export const WatchlistRow = part(watchlistRowView, 'WatchlistRow');
export const BookRow = part(bookRowView, 'BookRow');
export const TradeRow = part(tradeRowView, 'TradeRow');

export const PriceChart = live(priceChartView, 'PriceChart');
export const OrderBook = part(orderBookView, 'OrderBook');
export const Watchlist = part(watchlistView, 'Watchlist');
export const RecentTrades = part(recentTradesView, 'RecentTrades');
export const MarketStrip = part(marketStripView, 'MarketStrip');
export const MarketCompare = part(marketCompareView, 'MarketCompare');
export const PositionsBalances = part(positionsBalancesView, 'PositionsBalances');
export const OrderTicket = part(orderTicketView, 'OrderTicket');
export const AppBar = part(appBarView, 'AppBar');
export const PairBrowser = part(pairBrowserView, 'PairBrowser');
export const EdgeLadder = part(edgeLadderView, 'EdgeLadder');
export const GapLog = part(gapLogView, 'GapLog');
export const BookLean = part(bookLeanView, 'BookLean');

import { deskView } from './layouts/Desk.model';
export const Desk = live(deskView, 'Desk');

import { relativeMovementView } from './widgets/RelativeMovement/RelativeMovement.model';
export const RelativeMovement = part(relativeMovementView, 'RelativeMovement');

import { stateTagView } from './parts/StateTag/StateTag.model';
import { relativeMatrixView } from './parts/RelativeMatrix/RelativeMatrix.model';
import { transitionMatrixView } from './parts/TransitionMatrix/TransitionMatrix.model';
import { markovView } from './widgets/Markov/Markov.model';
export const StateTag = part(stateTagView, 'StateTag');
export const RelativeMatrix = part(relativeMatrixView, 'RelativeMatrix');
export const TransitionMatrix = part(transitionMatrixView, 'TransitionMatrix');
export const Markov = part(markovView, 'Markov');

import { tradeHistoryView } from './widgets/TradeHistory/TradeHistory.model';
export const TradeHistory = part(tradeHistoryView, 'TradeHistory');
