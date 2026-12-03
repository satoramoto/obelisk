// Sample market data for the stories, taken from the Figma file's widgets (prices, sizes,
// venues, times as drawn on 2026-12-01) and filled out with seeded series where Figma draws
// a shape rather than numbers (candles, sparklines, the compare lines). Not live data.
import { bridge, seeded } from './random';
import type { PairBrowserRow } from '../widgets/PairBrowser/PairBrowser.model';
import type { Venue } from '../parts/VenueTag/VenueTag.model';

export interface Market {
  symbol: string;
  name: string;
  last: number;
  change: number;
  decimals: number;
}

export const markets: Market[] = [
  { symbol: 'BTC-USD', name: 'Bitcoin', last: 97412.5, change: 2.41, decimals: 2 },
  { symbol: 'ETH-USD', name: 'Ethereum', last: 3684.21, change: 1.87, decimals: 2 },
  { symbol: 'SOL-USD', name: 'Solana', last: 212.84, change: -3.12, decimals: 2 },
  { symbol: 'XRP-USD', name: 'XRP', last: 2.3418, change: 0.64, decimals: 4 },
  { symbol: 'LINK-USD', name: 'Chainlink', last: 24.913, change: 4.22, decimals: 3 },
  { symbol: 'AVAX-USD', name: 'Avalanche', last: 41.07, change: -1.95, decimals: 2 },
  { symbol: 'DOGE-USD', name: 'Dogecoin', last: 0.38214, change: -0.88, decimals: 5 },
  { symbol: 'ADA-USD', name: 'Cardano', last: 1.0472, change: 0.31, decimals: 4 },
  { symbol: 'ARB-USD', name: 'Arbitrum', last: 0.9821, change: -2.47, decimals: 4 },
  { symbol: 'ETH-BTC', name: 'Ether / Bitcoin', last: 0.03782, change: -0.53, decimals: 5 },
];

/** 24 hourly closes ending at the market's last, starting where its change says it opened. */
export function sparkFor(market: Market, index: number): number[] {
  const open = market.last / (1 + market.change / 100);
  return bridge(open, market.last, 23, Math.abs(market.last - open) * 0.35 + market.last * 0.002, 100 + index);
}

export const watchlist = markets.map((market, index) => ({ ...market, spark: sparkFor(market, index) }));

/** The strip shows the first nine (Figma: Widget/Market Strip). */
export const strip = markets.slice(0, 9);

// Order Book, BTC-USD, aggregated (Figma: Widget/Order Book). Asks from the far level in to the
// spread; bids from the spread out. Totals are cumulative from the spread.
export const book = {
  symbol: 'BTC-USD',
  base: 'BTC',
  quote: 'USD',
  step: 0.5,
  asks: [
    [97416.5, 0.73], [97416.0, 2.4199], [97415.5, 0.9283], [97415.0, 0.5935],
    [97414.5, 1.0684], [97414.0, 1.9311], [97413.5, 1.1408], [97413.0, 0.05],
  ] as [number, number][],
  bids: [
    [97412.5, 1.08], [97412.0, 0.3475], [97411.5, 0.9369], [97411.0, 2.9059],
    [97410.5, 0.5485], [97410.0, 1.0566], [97409.5, 0.134], [97409.0, 1.0277],
  ] as [number, number][],
  last: 97412.5,
  lastChange: 2.41,
  /** Each venue's share of the visible depth, in percent. */
  mix: { CB: 42, KR: 31, CDC: 27 } as Record<Venue, number>,
};

// Recent Trades, BTC-USD (Figma: Widget/Recent Trades), newest first.
export const trades: { side: 'buy' | 'sell'; price: number; size: number; venue: Venue; time: string }[] = [
  ['sell', 97412.5, 0.002, 'CB', '15:30:42'], ['buy', 97413.0, 0.3003, 'KR', '15:30:39'],
  ['buy', 97412.5, 0.3995, 'CDC', '15:30:36'], ['sell', 97412.0, 0.2334, 'CB', '15:30:33'],
  ['buy', 97412.5, 0.0912, 'CB', '15:30:30'], ['buy', 97412.0, 2.5022, 'CDC', '15:30:27'],
  ['sell', 97411.5, 0.3795, 'KR', '15:30:24'], ['buy', 97412.0, 0.1548, 'CB', '15:30:21'],
  ['buy', 97411.5, 0.1758, 'CDC', '15:30:18'], ['sell', 97411.0, 0.3865, 'CDC', '15:30:15'],
  ['buy', 97411.5, 0.3405, 'CB', '15:30:12'], ['buy', 97411.0, 0.0686, 'KR', '15:30:09'],
  ['sell', 97410.5, 0.2518, 'CB', '15:30:06'], ['buy', 97411.0, 0.4014, 'CDC', '15:30:03'],
  ['buy', 97410.5, 0.2845, 'KR', '15:30:00'], ['sell', 97410.0, 0.025, 'CB', '15:29:57'],
].map(([side, price, size, venue, time]) => ({ side, price, size, venue, time }) as never);

export interface Candle {
  /** Start of the candle, ISO 8601 UTC. */
  time: string;
  open: number;
  high: number;
  low: number;
  close: number;
  volume: number;
}

/** 64 hourly BTC-USD candles from 2026-11-28 00:00 UTC: sideways, then the rally the Figma chart draws. */
export function sampleCandles(): Candle[] {
  const random = seeded(7);
  const flat = bridge(95480, 95420, 36, 140, 11);
  const rally = bridge(95420, 96980.1, 27, 120, 12).slice(1);
  const opens = [...flat, ...rally];
  const start = Date.UTC(2026, 10, 28, 0, 0);
  const candles: Candle[] = [];
  for (let i = 0; i < opens.length - 1; i++) {
    const open = opens[i];
    const close = opens[i + 1];
    const wick = 40 + random() * 160;
    candles.push({
      time: new Date(start + i * 3600_000).toISOString(),
      open: round(open),
      close: round(close),
      high: round(Math.max(open, close) + random() * wick),
      low: round(Math.min(open, close) - random() * wick),
      volume: round(40 + random() * 160 + Math.abs(close - open) * 0.3),
    });
  }
  // The last candle is the one the toolbar reads out (O H L C in Figma).
  candles.push({ time: new Date(start + candles.length * 3600_000).toISOString(), open: 96980.1, high: 97640.2, low: 96812.4, close: 97412.5, volume: 182 });
  return candles;
}

function round(value: number): number {
  return Math.round(value * 100) / 100;
}

/** 24H of % change from the period start, every 30 minutes (Figma: Widget/Market Compare). */
export const compare = [
  { label: 'BTC', end: 2.41, color: 'amber' },
  { label: 'ETH', end: 1.87, color: 'violet' },
  { label: 'SOL', end: -3.12, color: 'cyan' },
  { label: 'LINK', end: 4.22, color: 'lime' },
  { label: 'XRP', end: 0.64, color: 'neutral' },
].map((series, index) => ({ ...series, points: bridge(0, series.end, 48, 0.2, 40 + index).map((p, i) => (i === 0 ? 0 : p)) })) as {
  label: string;
  end: number;
  color: 'amber' | 'violet' | 'cyan' | 'lime' | 'neutral';
  points: number[];
}[];

// Pair Browser, searching "sol" in USD (Widget/Pair Browser). Which venues list each pair is
// illustrative, not read from the exchanges.
export const pairs: PairBrowserRow[] = [
  { symbol: 'SOL-USD', name: 'Solana', venues: ['CB', 'KR', 'CDC'], watched: true },
  { symbol: 'SOLV-USD', name: 'Solv Protocol', venues: ['CB'], watched: false },
  { symbol: 'SOLO-USD', name: 'Sologenic', venues: ['KR', 'CDC'], watched: false },
];

// PEARL across venues, from the books read live on 2026-12-03 around 16:30 UTC (Gate's USDT at
// Kraken's USDT/USD of 0.9989). Not live data.
export const edgeVenues = [
  { venue: 'CB' as Venue, quote: 'USD', bid: 1.5046, ask: 1.5075, spreadBps: 19.3, bidDepth: 5629, askDepth: 7547 },
  { venue: 'KR' as Venue, quote: 'USD', bid: 1.5046, ask: 1.5072, spreadBps: 17.3, bidDepth: 10093, askDepth: 11674 },
  { venue: 'GT' as Venue, quote: 'USDT', bid: 1.5083, ask: 1.5096, spreadBps: 8.6, bidDepth: 12308, askDepth: 6951 },
];

export const edgeRoutes = [
  { size: 1000, buy: 'KR' as Venue, sell: 'GT' as Venue, grossBps: 7.3, netBps: -12.7 },
  { size: 5000, buy: 'KR' as Venue, sell: 'GT' as Venue, grossBps: 2.1, netBps: -17.9 },
  { size: 25000, buy: 'CB' as Venue, sell: 'KR' as Venue, grossBps: -118.4, netBps: -118.4 },
];

export const gaps = [
  { time: '16:41:52', buy: 'GT' as Venue, sell: 'KR' as Venue, peakBps: 74.8, netBps: 54.8, seconds: 14, size: 5000, open: true },
  { time: '16:36:10', buy: 'GT' as Venue, sell: 'CB' as Venue, peakBps: 43.9, netBps: 23.9, seconds: 21, size: 1000 },
  { time: '16:31:16', buy: 'GT' as Venue, sell: 'KR' as Venue, peakBps: 43.6, netBps: 23.6, seconds: 9, size: 1000 },
  { time: '16:00:04', buy: 'CB' as Venue, sell: 'KR' as Venue, peakBps: 207.5, netBps: 207.5, seconds: 95, size: 25000 },
  { time: '15:20:31', buy: 'KR' as Venue, sell: 'GT' as Venue, peakBps: 12.0, netBps: -8.0, seconds: 3, size: 1000 },
];

export const gapHours = [0, 1, 0, 0, 2, 0, 1, 0, 0, 0, 3, 1, 0, 0, 0, 1, 2, 0, 0, 4, 6, 2, 1, 3];

export const leanRows = [
  { venue: 'CB' as Venue, imbalance: -0.15, micropriceBps: -2.1 },
  { venue: 'KR' as Venue, imbalance: -0.07, micropriceBps: 0.6 },
  { venue: 'GT' as Venue, imbalance: 0.28, micropriceBps: 3.4 },
];

export const leads = [
  { leader: 'CB' as Venue, follower: 'GT' as Venue, lagSeconds: 2, correlation: 0.41 },
  { leader: 'CB' as Venue, follower: 'KR' as Venue, lagSeconds: 0, correlation: 0.63 },
];
