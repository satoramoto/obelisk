import type { Meta, StoryObj } from '@storybook/react-vite';
import { AppBar, MarketCompare, MarketStrip, OrderBook, OrderTicket, PositionsBalances, PriceChart, RecentTrades, Watchlist, PairBrowser, EdgeLadder, GapLog, BookLean } from '../components';
import { book, compare, edgeRoutes, edgeVenues, gapHours, gaps, leads, leanRows, markets, pairs, sampleCandles, strip, trades, watchlist } from '../fixtures/sample';

// The nine widgets of the Figma file's Components page, at their Figma sizes, on sample data.
const meta: Meta = { title: 'Widgets' };
export default meta;

const candles = sampleCandles();

export const PriceChartAggregated: StoryObj<typeof PriceChart> = {
  name: 'Price Chart',
  render: (args) => <PriceChart {...args} />,
  args: { symbol: 'BTC-USD', candles, interval: '1H', source: 'Aggregated', link: 'amber' },
};

export const PriceChartOneVenue: StoryObj<typeof PriceChart> = {
  name: 'Price Chart · one venue, 4H',
  render: (args) => <PriceChart {...args} />,
  args: { symbol: 'BTC-USD', candles: candles.slice(-40), interval: '4H', source: 'Kraken', link: 'amber' },
};

export const OrderBookAggregated: StoryObj<typeof OrderBook> = {
  name: 'Order Book',
  render: (args) => <OrderBook {...args} />,
  args: { ...book, source: 'Aggregated' },
};

export const OrderBookOneVenue: StoryObj<typeof OrderBook> = {
  name: 'Order Book · Coinbase only',
  render: (args) => <OrderBook {...args} />,
  args: { ...book, source: 'CB' },
};

export const WatchlistFavorites: StoryObj<typeof Watchlist> = {
  name: 'Watchlist',
  render: (args) => <Watchlist {...args} />,
  args: { rows: watchlist, selected: 'BTC-USD', list: 'Favorites' },
};

export const WatchlistSearch: StoryObj<typeof Watchlist> = {
  name: 'Watchlist · searching',
  render: (args) => <Watchlist {...args} />,
  args: { rows: watchlist, selected: 'BTC-USD', query: 'eth' },
};

export const WatchlistNoMatch: StoryObj<typeof Watchlist> = {
  name: 'Watchlist · no match',
  render: (args) => <Watchlist {...args} />,
  args: { rows: watchlist, query: 'pepe' },
};

export const RecentTradesAll: StoryObj<typeof RecentTrades> = {
  name: 'Recent Trades',
  render: (args) => <RecentTrades {...args} />,
  args: { symbol: 'BTC-USD', base: 'BTC', quote: 'USD', trades },
};

export const RecentTradesLarge: StoryObj<typeof RecentTrades> = {
  name: 'Recent Trades · ≥ $50k only',
  render: (args) => <RecentTrades {...args} />,
  args: { symbol: 'BTC-USD', base: 'BTC', quote: 'USD', trades, largeOnly: true },
};

export const MarketStripLive: StoryObj<typeof MarketStrip> = {
  name: 'Market Strip',
  render: (args) => <MarketStrip {...args} />,
  args: { markets: strip, width: 1400 },
};

export const MarketStripStale: StoryObj<typeof MarketStrip> = {
  name: 'Market Strip · feeds down',
  render: (args) => <MarketStrip {...args} />,
  args: { markets: markets.slice(0, 5), live: false },
};

export const MarketCompare24H: StoryObj<typeof MarketCompare> = {
  name: 'Market Compare',
  render: (args) => <MarketCompare {...args} />,
  args: { series: compare, period: '24H' },
};

export const PositionsReadOnly: StoryObj<typeof PositionsBalances> = {
  name: 'Positions & Balances (v2 slot)',
  render: (args) => <PositionsBalances {...args} />,
  args: { tab: 'Positions' },
};

export const OrderTicketReserved: StoryObj<typeof OrderTicket> = {
  name: 'Order Ticket (v2 slot)',
  render: (args) => <OrderTicket {...args} />,
  args: { symbol: 'BTC-USD', base: 'BTC', quote: 'USD', last: 97412.5 },
};

export const AppBarLive: StoryObj<typeof AppBar> = {
  name: 'App Bar',
  parameters: { layout: 'fullscreen' },
  render: (args) => <AppBar {...args} />,
  args: { layouts: ['Desk', 'Compare', 'Majors 4-up'], layout: 'Desk', initial: 'S' },
};

export const AppBarPartial: StoryObj<typeof AppBar> = {
  name: 'App Bar · Kraken down, editing',
  parameters: { layout: 'fullscreen' },
  render: (args) => <AppBar {...args} />,
  args: { layouts: ['Desk', 'Compare', 'Majors 4-up'], layout: 'Desk', connected: ['CB', 'CDC'], editing: true, initial: 'S' },
};

export const PairBrowserSearching: StoryObj<typeof PairBrowser> = {
  name: 'Pair Browser · searching',
  render: (args) => <PairBrowser {...args} />,
  args: { rows: pairs, query: 'sol', note: '3 of 2,431 pairs' },
};

export const PairBrowserEmpty: StoryObj<typeof PairBrowser> = {
  name: 'Pair Browser · no match',
  render: (args) => <PairBrowser {...args} />,
  args: { rows: [], query: 'zzz', quote: 'All' },
};

export const EdgeLadderPearl: StoryObj<typeof EdgeLadder> = {
  name: 'Edge · PEARL',
  render: (args) => <EdgeLadder {...args} />,
  args: { symbol: 'PEARL', venues: edgeVenues, routes: edgeRoutes, size: 1000, width: 900, height: 400 },
};

export const GapLogPearl: StoryObj<typeof GapLog> = {
  name: 'Gaps · PEARL',
  render: (args) => <GapLog {...args} />,
  args: { symbol: 'PEARL', gaps, hours: gapHours, width: 900, height: 420 },
};

export const BookLeanPearl: StoryObj<typeof BookLean> = {
  name: 'Lean · PEARL',
  render: (args) => <BookLean {...args} />,
  args: { symbol: 'PEARL', rows: leanRows, leads },
};

import { RelativeMovement } from '../components';
import { relativeRows, relativeMissing } from '../fixtures/relative';

export const RelativeToBtc: StoryObj<typeof RelativeMovement> = {
  name: 'Relative to BTC', render: (args) => <RelativeMovement {...args} />,
  args: { rows: relativeRows, period: '6H' },
};
export const RelativeInsufficient: StoryObj<typeof RelativeMovement> = {
  name: 'Relative to BTC · incomplete history', render: (args) => <RelativeMovement {...args} />,
  args: { rows: relativeMissing },
};
export const RelativeEmpty: StoryObj<typeof RelativeMovement> = {
  name: 'Relative to BTC · no watched pairs', render: (args) => <RelativeMovement {...args} />,
  args: { rows: [] },
};
