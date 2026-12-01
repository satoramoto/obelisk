// Widget/Price Chart: candles for one market, aggregated across venues or from one, with volume
// under them, an SMA, and the last price tagged on the axis. Read-only in v1; order lines and
// click-to-trade land on this plot in v2.
import { h } from '../../view';
import { price } from '../../format';
import type { Candle } from '../../fixtures/sample';
import { panelView, toolbarView } from '../../parts/Panel/Panel.model';
import { tabsView } from '../../parts/Tabs/Tabs.model';
import type { LinkGroup } from '../../parts/PanelHeader/PanelHeader.model';

export interface PriceChartProps {
  symbol: string;
  candles: Candle[];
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

const AXIS_RIGHT = 72;
const AXIS_BOTTOM = 22;
const HEADER = 36;
const TOOLBAR = 35;
const VOLUME_SHARE = 0.12;

/** A round step for about `count` gridlines across `span`: 1, 2 or 5 × 10^n. */
export function niceStep(span: number, count = 6): number {
  const raw = span / count;
  const power = 10 ** Math.floor(Math.log10(raw));
  const unit = raw / power;
  return (unit < 1.5 ? 1 : unit < 3.5 ? 2 : unit < 7.5 ? 5 : 10) * power;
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

function timeLabel(iso: string): string {
  const date = new Date(iso);
  const hh = date.getUTCHours();
  if (hh === 0) return date.toLocaleString('en-US', { month: 'short', day: 'numeric', timeZone: 'UTC' });
  return `${String(hh).padStart(2, '0')}:00`;
}

export function priceChartPlot({ candles, width, height, smaPeriod, decimals, symbol, interval, source }: {
  candles: Candle[]; width: number; height: number; smaPeriod: number; decimals: number; symbol: string; interval: string; source: string;
}) {
  const plotW = width - AXIS_RIGHT;
  const plotH = height - AXIS_BOTTOM;
  const priceH = plotH * (1 - VOLUME_SHARE) - 8;
  const lows = Math.min(...candles.map((c) => c.low));
  const highs = Math.max(...candles.map((c) => c.high));
  const pad = (highs - lows) * 0.08;
  const min = lows - pad;
  const max = highs + pad;
  const y = (value: number) => 8 + (1 - (value - min) / (max - min)) * (priceH - 8);
  const slot = plotW / candles.length;
  const body = Math.max(1, Math.min(9, slot * 0.62));
  const x = (index: number) => slot * index + slot / 2;
  const maxVolume = Math.max(...candles.map((c) => c.volume));
  const step = niceStep(max - min);
  const grid: number[] = [];
  for (let level = Math.ceil(min / step) * step; level <= max; level += step) grid.push(level);
  const averages = sma(candles, smaPeriod);
  const smaPath = averages
    .map((value, index) => (value === undefined ? '' : `${averages[index - 1] === undefined ? 'M' : 'L'}${x(index).toFixed(1)} ${y(value).toFixed(1)}`))
    .join(' ');
  const last = candles[candles.length - 1];
  const lastUp = last.close >= last.open;
  const lastSma = averages[averages.length - 1];

  return h(
    'svg',
    { class: 'ob-price-chart__plot', width, height, viewBox: `0 0 ${width} ${height}`, role: 'img', 'aria-label': `${symbol} ${interval} candles, last ${price(last.close, decimals)}` },
    grid.map((level) => [
      h('line', { class: 'ob-chart-grid', x1: 0, x2: plotW, y1: y(level).toFixed(1), y2: y(level).toFixed(1) }),
      h('text', { class: 'ob-chart-axis', x: plotW + 8, y: (y(level) + 3).toFixed(1) }, price(level, decimals)),
    ]),
    h('line', { class: 'ob-chart-rule', x1: plotW, x2: plotW, y1: 0, y2: plotH }),
    h('line', { class: 'ob-chart-rule', x1: 0, x2: width, y1: plotH, y2: plotH }),
    candles.map((candle, index) => {
      const up = candle.close >= candle.open;
      const top = y(Math.max(candle.open, candle.close));
      const volH = (candle.volume / maxVolume) * plotH * VOLUME_SHARE;
      return h('g', { class: 'ob-candle', 'data-direction': up ? 'up' : 'down' },
        h('line', { x1: x(index).toFixed(1), x2: x(index).toFixed(1), y1: y(candle.high).toFixed(1), y2: y(candle.low).toFixed(1) }),
        h('rect', { x: (x(index) - body / 2).toFixed(1), y: top.toFixed(1), width: body.toFixed(1), height: Math.max(1, y(Math.min(candle.open, candle.close)) - top).toFixed(1), rx: 1 }),
        h('rect', { class: 'ob-candle__volume', x: (x(index) - body / 2).toFixed(1), y: (plotH - volH).toFixed(1), width: body.toFixed(1), height: volH.toFixed(1) }),
      );
    }),
    h('path', { class: 'ob-chart-sma', d: smaPath }),
    h('line', { class: 'ob-chart-last', 'data-direction': lastUp ? 'up' : 'down', x1: 0, x2: plotW, y1: y(last.close).toFixed(1), y2: y(last.close).toFixed(1) }),
    h('g', { class: 'ob-chart-tag', 'data-direction': lastUp ? 'up' : 'down' },
      h('rect', { x: plotW + 4, y: (y(last.close) - 8).toFixed(1), width: AXIS_RIGHT - 8, height: 16, rx: 2 }),
      h('text', { x: plotW + 10, y: (y(last.close) + 3.5).toFixed(1) }, price(last.close, decimals)),
    ),
    candles.map((candle, index) =>
      new Date(candle.time).getUTCHours() % 6 === 0
        ? h('text', { class: 'ob-chart-axis', x: (x(index) - 4).toFixed(1), y: plotH + 15 }, timeLabel(candle.time))
        : null,
    ),
    h('text', { class: 'ob-chart-legend', x: 10, y: 20 }, `${symbol} · ${interval} · ${source}`),
    lastSma !== undefined && [
      h('line', { class: 'ob-chart-legend-swatch', x1: 160, x2: 170, y1: 16.5, y2: 16.5 }),
      h('text', { class: 'ob-chart-legend-sma', x: 174, y: 20 }, `SMA ${smaPeriod}  ${price(lastSma, decimals)}`),
    ],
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
}: PriceChartProps) {
  const last = candles[candles.length - 1];
  const ohlc: [string, number, string?][] = [
    ['O', last.open], ['H', last.high], ['L', last.low], ['C', last.close, last.close >= last.open ? 'ob-up' : 'ob-down'],
  ];
  return panelView(
    { title: 'Chart', symbol, link, width, height },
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
      priceChartPlot({ candles, width: width - 2, height: height - HEADER - TOOLBAR - 2, smaPeriod, decimals, symbol, interval, source }),
    ),
  );
}
