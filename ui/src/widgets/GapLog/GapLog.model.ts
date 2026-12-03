// Widget/Gaps: every time one exchange's bid for the coin stood above another's ask for at least $1k,
// walked through both books: when it opened, the route, how wide it got before and after fees, how
// long it lasted and how deep it went. A bar a hour shows when they happen. This is what says whether
// a coin is worth trading across exchanges, from our own data.
import { h } from '../../view';
import { bps, dollars, lasted } from '../../format';
import { panelView, toolbarView, columnsView, type PanelChrome } from '../../parts/Panel/Panel.model';
import { tabsView } from '../../parts/Tabs/Tabs.model';
import { venueTagView, type Venue } from '../../parts/VenueTag/VenueTag.model';
import type { LinkGroup } from '../../parts/PanelHeader/PanelHeader.model';

export interface Gap {
  /** When it opened, UTC, as HH:MM:SS. */
  time: string;
  buy: Venue;
  sell: Venue;
  peakBps: number;
  /** Null when a venue's fee is not set. */
  netBps: number | null;
  seconds: number;
  /** The largest size still crossed at its widest, in dollars. */
  size: number;
  open?: boolean;
}

export interface GapLogProps extends PanelChrome {
  symbol: string;
  gaps: Gap[];
  /** How many opened in each of the last 24 hours, oldest first. */
  hours: number[];
  /** The hour each bar ends, oldest first: the first, middle and last are labelled. */
  hourLabels?: string[];
  filter?: string;
  filters?: string[];
  link?: LinkGroup;
  width?: number;
  height?: number;
}

const BAR_H = 44;

function median(values: number[]): number {
  if (!values.length) return 0;
  const sorted = [...values].sort((a, b) => a - b);
  const mid = Math.floor(sorted.length / 2);
  return sorted.length % 2 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;
}

export function gapLogView({
  symbol, gaps, hours, hourLabels = ['24h ago', '12h ago', 'Now'], filter = 'All', filters = ['All', 'Net > 0'], link = 'amber', width = 1268, height = 478,
  expanded, menu,
}: GapLogProps) {
  const shown = filter === 'Net > 0' ? gaps.filter((gap) => gap.netBps !== null && gap.netBps > 0) : gaps;
  const most = Math.max(1, ...hours);
  const stat = (label: string, value: string) => h('span', { class: 'ob-gaps__stat' }, h('span', { class: 'ob-muted' }, label), h('span', { class: 'ob-num' }, value));
  return panelView(
    { title: 'Gaps', symbol, link, width, height, expanded, menu },
    toolbarView(
      tabsView({ tabs: filters, active: filter, label: 'Filter' }),
      h('span', { class: 'ob-spacer' }),
      h('span', { class: 'ob-toolbar__note' }, 'books crossed for $1k or more · last 24h'),
    ),
    h('div', { class: 'ob-gaps__summary' },
      stat('Gaps', String(shown.length)),
      stat('Open now', String(shown.filter((gap) => gap.open).length)),
      stat('Median', lasted(median(shown.map((gap) => gap.seconds)))),
      stat('Widest', shown.length ? bps(Math.max(...shown.map((gap) => gap.peakBps))) : '—'),
      h('svg', { class: 'ob-gaps__hours', width: hours.length * 8, height: BAR_H + 12, viewBox: `0 0 ${hours.length * 8} ${BAR_H + 12}`, role: 'img', 'aria-label': 'Gaps opened each hour, last 24 hours' },
        hours.map((count, i) => {
          const tall = Math.round((count / most) * BAR_H);
          return h('rect', { class: 'ob-gaps__bar', x: i * 8, y: BAR_H - tall, width: 6, height: tall });
        }),
        hourLabels.map((label, i) =>
          h('text', { class: 'ob-chart-axis', x: ((i / (hourLabels.length - 1)) * hours.length * 8).toFixed(1), y: BAR_H + 10, 'text-anchor': i === 0 ? 'start' : i === hourLabels.length - 1 ? 'end' : 'middle' }, label),
        ),
      ),
    ),
    columnsView([{ label: 'Opened', width: 80 }, { label: 'Buy → sell', width: 110 }, { label: 'Widest', width: 80, align: 'end' }, { label: 'Net', width: 80, align: 'end' }, { label: 'Lasted', width: 70, align: 'end' }, { label: 'Depth', width: 60, align: 'end' }, { label: '' }]),
    shown.length
      ? h('div', { class: 'ob-gaps__rows', role: 'rowgroup' },
        shown.map((gap) =>
          h('div', { class: 'ob-gaps__row ob-num', role: 'row', 'data-open': gap.open ? 'true' : undefined },
            h('span', { class: 'ob-gaps__time', role: 'cell' }, gap.time),
            h('span', { class: 'ob-gaps__route', role: 'cell' }, venueTagView({ venue: gap.buy }), '→', venueTagView({ venue: gap.sell })),
            h('span', { class: 'ob-gaps__figure ob-up', role: 'cell' }, bps(gap.peakBps)),
            h('span', { class: `ob-gaps__figure ${gap.netBps === null ? 'ob-muted' : gap.netBps > 0 ? 'ob-up' : 'ob-down'}`, role: 'cell' }, gap.netBps === null ? 'fee not set' : bps(gap.netBps)),
            h('span', { class: 'ob-gaps__figure', role: 'cell' }, gap.open ? 'open' : lasted(gap.seconds)),
            h('span', { class: 'ob-gaps__figure', role: 'cell' }, dollars(gap.size)),
          ),
        ),
      )
      : h('p', { class: 'ob-empty' }, `No gaps for ${symbol} in the last 24 hours.`),
  );
}
