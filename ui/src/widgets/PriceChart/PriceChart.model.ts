// Widget/Price Chart: candles for one market, aggregated across venues or from one, with volume
// under them, an SMA, and the last price tagged on the axis. Read-only in v1; order lines and
// click-to-trade land on this plot in v2.
//
// The plot is TradingView's Lightweight Charts (Apache-2.0), drawn in the browser by
// src/live/price_chart.js from the candles this model writes into the markup. The model writes the
// frame, the toolbar, the legend and the data; the canvas is the library's.
import { h } from '../../view';
import { price } from '../../format';
import type { Candle } from '../../fixtures/sample';
import { panelView, toolbarView, type PanelChrome } from '../../parts/Panel/Panel.model';
import { tabsView } from '../../parts/Tabs/Tabs.model';
import type { LinkGroup } from '../../parts/PanelHeader/PanelHeader.model';

export interface PriceChartProps extends PanelChrome {
  symbol: string;
  candles: Candle[];
  empty?: string;
  interval?: string;
  intervals?: string[];
  /** 'Aggregated', or the venue the candles come from. */
  source?: string;
  smaPeriod?: number;
  link?: LinkGroup;
  width?: number;
  height?: number;
  decimals?: number;
}

/** Simple moving average of closes; undefined until `period` candles have closed. */
export function sma(candles: Candle[], period: number): (number | undefined)[] {
  let sum = 0;
  return candles.map((candle, index) => {
    sum += candle.close;
    if (index >= period) sum -= candles[index - period].close;
    return index >= period - 1 ? sum / period : undefined;
  });
}

/**
 * The candles as the chart reads them: `[[time, open, high, low, close, volume], …]`, time in
 * Unix seconds (UTC), each number as JavaScript's String(number) writes it, so Rails writes the
 * same characters.
 */
export function chartSeries(candles: Candle[]): string {
  const rows = candles.map((c) => [Date.parse(c.time) / 1000, c.open, c.high, c.low, c.close, c.volume].map(String).join(','));
  return `[${rows.map((row) => `[${row}]`).join(',')}]`;
}

export function priceChartPlot({ candles, smaPeriod, decimals, symbol, interval, source }: {
  candles: Candle[]; smaPeriod: number; decimals: number; symbol: string; interval: string; source: string;
}) {
  const last = candles[candles.length - 1];
  const lastSma = sma(candles, smaPeriod).at(-1);
  return h(
    'div',
    {
      class: 'ob-price-chart__plot',
      'data-controller': 'price-chart',
      'data-price-chart-candles-value': chartSeries(candles),
      'data-price-chart-view-value': `${symbol} ${interval}`,
      'data-price-chart-sma-value': smaPeriod,
      'data-price-chart-decimals-value': decimals,
      role: 'img',
      'aria-label': `${symbol} ${interval} candles, last ${price(last.close, decimals)}`,
    },
    h('div', { class: 'ob-price-chart__canvas', 'data-price-chart-target': 'canvas', 'data-turbo-permanent': true }),
    h('div', { class: 'ob-chart-legend' },
      h('span', { class: 'ob-chart-legend__title' }, `${symbol} · ${interval} · ${source}`),
      lastSma !== undefined && h('span', { class: 'ob-chart-legend__sma' },
        h('span', { class: 'ob-chart-legend__swatch' }), `SMA ${smaPeriod}  ${price(lastSma, decimals)}`),
    ),
  );
}

export function priceChartView({
  symbol,
  candles,
  interval = '1H',
  intervals = ['1m', '5m', '15m', '1H', '4H', '1D', '1W'],
  source = 'Aggregated',
  smaPeriod = 12,
  link = 'amber',
  width = 760,
  height = 460,
  decimals = 2,
  expanded, menu, empty,
}: PriceChartProps) {
  const last = candles[candles.length - 1];
  const ohlc: [string, number, string?][] = last ? [
    ['O', last.open], ['H', last.high], ['L', last.low], ['C', last.close, last.close >= last.open ? 'ob-up' : 'ob-down'],
  ] : [];
  return panelView(
    { title: 'Chart', symbol, link, width, height, expanded, menu },
    toolbarView(
      tabsView({ tabs: intervals, active: interval, label: 'Interval' }),
      h('span', { class: 'ob-toolbar__rule' }),
      tabsView({ tabs: ['Candles', 'Indicators'], active: 'Candles', label: 'Chart' }),
      h('span', { class: 'ob-spacer' }),
      h('dl', { class: 'ob-ohlc' },
        ohlc.map(([key, value, tone]) => h('div', { class: 'ob-ohlc__item' }, h('dt', {}, key), h('dd', { class: `ob-num ${tone ?? ''}`.trim() }, price(value, decimals)))),
      ),
    ),
    h('div', { class: 'ob-price-chart__body' },
      candles.length ? priceChartPlot({ candles, smaPeriod, decimals, symbol, interval, source }) : h('p', { class: 'ob-empty' }, empty),
    ),
  );
}
