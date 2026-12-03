// Widget/Market Compare: several markets as % change from the period start, so different price
// scales compare directly. It has its own link group (Cyan in the file) so it can follow a
// different selection than the main chart.
import { h } from '../../view';
import { direction, percent } from '../../format';
import { panelView, toolbarView, type PanelChrome } from '../../parts/Panel/Panel.model';
import { tabsView } from '../../parts/Tabs/Tabs.model';
import type { LinkGroup } from '../../parts/PanelHeader/PanelHeader.model';

export interface CompareSeries {
  label: string;
  /** % change from the period start at each point; the first is 0. */
  points: number[];
  color: 'amber' | 'violet' | 'cyan' | 'lime' | 'neutral';
}

export interface MarketCompareProps extends PanelChrome {
  series: CompareSeries[];
  period?: string;
  periods?: string[];
  /** Labels under the plot, spread evenly from start to now. */
  ticks?: string[];
  link?: LinkGroup;
  width?: number;
  height?: number;
}

const HEADER = 36;
const TOOLBAR = 35;
const LEGEND = 26;
const AXIS_RIGHT = 48;
const AXIS_BOTTOM = 20;

/**
 * The symmetric range the gridlines span: the largest move rounded to an even percent, letting a
 * line run up to half a percent past the outer gridline into the plot's top and bottom margin, as
 * LINK at +4.22% does past +4% in the Figma file.
 */
export function compareRange(series: CompareSeries[]): number {
  const largest = Math.max(1, ...series.flatMap((s) => s.points.map(Math.abs)));
  return Math.max(2, Math.ceil((largest - 0.5) / 2) * 2);
}

export function marketCompareView({
  series, period = '24H', periods = ['24H', '7D', '30D', 'YTD'], ticks = ['00:00', '06:00', '12:00', '18:00', 'Now'], link = 'cyan', width = 560, height = 340,
  expanded, menu,
}: MarketCompareProps) {
  const plotW = width - 2 - AXIS_RIGHT;
  const plotH = height - 2 - HEADER - TOOLBAR - LEGEND - AXIS_BOTTOM;
  const range = compareRange(series);
  const y = (value: number) => 14 + ((range - value) / (range * 2)) * (plotH - 28);
  const levels: number[] = [];
  for (let level = range; level >= -range; level -= range / 2) levels.push(level);
  const path = (points: number[]) => points.map((p, i) => `${i ? 'L' : 'M'}${((i / (points.length - 1)) * plotW).toFixed(1)} ${y(p).toFixed(1)}`).join(' ');
  const levelLabel = (level: number) => (level === 0 ? '0%' : percent(level, 0));
  return panelView(
    { title: 'Compare', link, width, height, expanded, menu },
    toolbarView(
      tabsView({ tabs: periods, active: period, label: 'Period' }),
      h('span', { class: 'ob-spacer' }),
      h('span', { class: 'ob-toolbar__note' }, '% change, normalized'),
    ),
    h('ul', { class: 'ob-compare__legend' },
      series.map((s) => {
        const end = s.points[s.points.length - 1];
        return h('li', { class: 'ob-compare__key', 'data-link': s.color },
          h('span', { class: 'ob-compare__swatch' }),
          h('span', { class: 'ob-compare__label' }, s.label),
          h('span', { class: `ob-num ob-${direction(end)}` }, percent(end)),
        );
      }),
    ),
    h('svg', { class: 'ob-compare__plot', width: width - 2, height: plotH + AXIS_BOTTOM, viewBox: `0 0 ${width - 2} ${plotH + AXIS_BOTTOM}`, role: 'img', 'aria-label': `% change over ${period}` },
      levels.map((level) => [
        h('line', { class: level === 0 ? 'ob-compare__zero' : 'ob-chart-grid', x1: 0, x2: plotW, y1: y(level).toFixed(1), y2: y(level).toFixed(1) }),
        h('text', { class: 'ob-chart-axis', x: plotW + 8, y: (y(level) + 3).toFixed(1) }, levelLabel(level)),
      ]),
      series.map((s) => {
        const end = s.points[s.points.length - 1];
        return h('g', { class: 'ob-compare__series', 'data-link': s.color },
          h('path', { d: path(s.points) }),
          h('circle', { cx: plotW.toFixed(1), cy: y(end).toFixed(1), r: 3 }),
        );
      }),
      ticks.map((tick, i) =>
        h('text', { class: 'ob-chart-axis', x: ((i / (ticks.length - 1)) * plotW).toFixed(1), y: plotH + 14, 'text-anchor': i === 0 ? 'start' : i === ticks.length - 1 ? 'end' : 'middle' }, tick),
      ),
    ),
  );
}
