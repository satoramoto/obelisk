// The rules the parts and widgets work out from their data.
import { describe, expect, it } from 'vitest';
import { direction, percent, price, size } from './format';
import { cumulative, orderBookView } from './widgets/OrderBook/OrderBook.model';
import { chartSeries, sma } from './widgets/PriceChart/PriceChart.model';
import { compareRange } from './widgets/MarketCompare/MarketCompare.model';
import { largeLabel, recentTradesView } from './widgets/RecentTrades/RecentTrades.model';
import { watchlistView } from './widgets/Watchlist/Watchlist.model';
import { appBarView } from './widgets/AppBar/AppBar.model';
import { sparkPath } from './parts/Sparkline/Sparkline.model';
import { bridge } from './fixtures/random';
import { book, sampleCandles, trades, watchlist } from './fixtures/sample';
import { renderHtml } from './view/html';
import { h } from './view';

describe('format', () => {
  it('writes prices with grouping and fixed decimals', () => {
    expect(price(97412.5)).toBe('97,412.50');
    expect(price(0.38214, 5)).toBe('0.38214');
    expect(size(0.05)).toBe('0.0500');
  });
  it('signs a change with + or a typographic minus', () => {
    expect(percent(2.41)).toBe('+2.41%');
    expect(percent(-3.12)).toBe('−3.12%');
    expect(percent(0)).toBe('0.00%');
  });
  it('reads zero as up', () => {
    expect(direction(0)).toBe('up');
    expect(direction(-0.01)).toBe('down');
  });
});

describe('order book', () => {
  it('sums size outward from the spread', () => {
    expect(cumulative([[1, 1], [2, 0.5], [3, 2]])).toEqual([1, 1.5, 3.5]);
  });
  it('matches the totals the Figma book draws', () => {
    const html = renderHtml(orderBookView(book));
    expect(html).toContain('8.8620'); // far ask total
    expect(html).toContain('8.0371'); // far bid total
    expect(html).toContain('Spread 0.50');
  });
  it('leaves out the venue mix for a single venue', () => {
    expect(renderHtml(orderBookView({ ...book, source: 'KR' }))).not.toContain('ob-venue-mix');
  });
});

describe('price chart', () => {
  it('averages the last n closes', () => {
    const candles = [1, 2, 3, 4].map((close) => ({ time: '', open: close, high: close, low: close, close, volume: 1 }));
    expect(sma(candles, 2)).toEqual([undefined, 1.5, 2.5, 3.5]);
  });
  it('writes the candles as the live chart reads them, time in Unix seconds', () => {
    const candle = { time: '2026-11-28T01:00:00.000Z', open: 95480, high: 95512.4, low: 95401.25, close: 95420, volume: 61.5 };
    expect(chartSeries([candle])).toBe('[[1795827600,95480,95512.4,95401.25,95420,61.5]]');
    expect(JSON.parse(chartSeries([candle, candle]))).toHaveLength(2);
  });
  it('ends the sample on the candle the toolbar reads out', () => {
    expect(sampleCandles().at(-1)).toMatchObject({ open: 96980.1, high: 97640.2, low: 96812.4, close: 97412.5 });
  });
});

describe('recent trades', () => {
  it('calls a print large at or over the threshold in quote currency', () => {
    expect(largeLabel(50_000)).toBe('≥ $50k');
    const html = renderHtml(recentTradesView({ symbol: 'BTC-USD', base: 'BTC', quote: 'USD', trades, largeOnly: true }));
    expect(html.match(/ob-trade-row ob-num/g)).toHaveLength(1); // only the 2.5022 BTC print, ~$243k
  });
});

describe('watchlist', () => {
  it('filters by symbol or name', () => {
    const html = renderHtml(watchlistView({ rows: watchlist, query: 'bitcoin' }));
    expect(html.match(/ob-watchlist-row"/g)).toHaveLength(2); // BTC-USD and ETH-BTC (Ether / Bitcoin)
  });
});

describe('market compare', () => {
  it('spans the largest move to an even percent, with half a percent of margin', () => {
    expect(compareRange([{ label: 'A', color: 'amber', points: [0, 4.22, -3.12] }])).toBe(4);
    expect(compareRange([{ label: 'A', color: 'amber', points: [0, 0.2] }])).toBe(2);
    expect(compareRange([{ label: 'A', color: 'amber', points: [0, 4.9] }])).toBe(6);
  });
});

describe('app bar', () => {
  it('reads Live only when every venue is connected', () => {
    expect(renderHtml(appBarView({ layouts: ['Desk'], layout: 'Desk' }))).toContain('>Live<');
    expect(renderHtml(appBarView({ layouts: ['Desk'], layout: 'Desk', connected: ['CB'] }))).toContain('>Partial<');
  });
});

describe('sparkline and sample series', () => {
  it('draws a path across the full width', () => {
    expect(sparkPath([1, 2, 3], 48, 16)).toMatch(/^M0\.0 .* L48\.0 /);
  });
  it('bridges exactly from start to end', () => {
    const walk = bridge(10, 20, 12, 1, 3);
    expect(walk[0]).toBe(10);
    expect(walk[12]).toBeCloseTo(20, 10);
  });
});

describe('html', () => {
  it('escapes text and drops empty attributes', () => {
    expect(renderHtml(h('span', { title: 'a"b', hidden: false, class: undefined }, '<x>'))).toBe('<span title="a&quot;b">&lt;x&gt;</span>');
  });
});

describe('sample compare series', () => {
  it('stays inside the ±4% gridlines the Figma file draws, with margin', async () => {
    const { compare } = await import('./fixtures/sample');
    expect(compareRange(compare)).toBe(4);
  });
});
