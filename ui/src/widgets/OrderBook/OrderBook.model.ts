// Widget/Order Book (L2). Aggregated merges price levels from every connected venue; the tabs
// switch to one venue. Depth bars show cumulative size; the footer shows each venue's share of
// the visible depth. In v2 a click on a level prefills the order ticket.
import { h } from '../../view';
import { direction, price } from '../../format';
import { icon } from '../../icons';
import { panelView, toolbarView, columnsView, type PanelChrome } from '../../parts/Panel/Panel.model';
import { tabsView } from '../../parts/Tabs/Tabs.model';
import { bookRowView } from '../../parts/BookRow/BookRow.model';
import { venues, type Venue } from '../../parts/VenueTag/VenueTag.model';
import type { LinkGroup } from '../../parts/PanelHeader/PanelHeader.model';

export interface OrderBookProps extends PanelChrome {
  symbol: string;
  base: string;
  quote: string;
  /** Asks from the far level in to the spread, as [price, size]. */
  asks: [number, number][];
  /** Bids from the spread out, as [price, size]. */
  bids: [number, number][];
  last: number | null;
  lastChange: number;
  step: number;
  /** Each venue's share of visible depth, in percent; shown when aggregated. */
  mix?: Partial<Record<Venue, number>>;
  /** 'Aggregated' or a venue. */
  source?: 'Aggregated' | Venue;
  link?: LinkGroup;
  width?: number;
  height?: number;
  decimals?: number;
}

/** Cumulative size from the spread outward, for levels listed spread-first. */
export function cumulative(levels: [number, number][]): number[] {
  let sum = 0;
  return levels.map(([, size]) => (sum += size));
}

export const VENUE_COLOR: Record<Venue, LinkGroup> = { CB: 'amber', KR: 'violet', CDC: 'cyan', GT: 'lime' };

export function orderBookView({
  symbol, base, quote, asks, bids, last, lastChange, step, mix, source = 'Aggregated', link = 'amber', width = 320, height = 520, decimals = 2,
  expanded, menu,
}: OrderBookProps) {
  const askTotals = cumulative([...asks].reverse()).reverse();
  const bidTotals = cumulative(bids);
  const deepest = Math.max(...askTotals, ...bidTotals);
  const spread = asks.length && bids.length ? asks[asks.length - 1][0] - bids[0][0] : null;
  return panelView(
    { title: 'Order Book', symbol, link, width, height, expanded, menu },
    toolbarView(
      tabsView({ tabs: ['Aggregated', ...venues], active: source, label: 'Venue' }),
      h('span', { class: 'ob-spacer' }),
      h('button', { type: 'button', class: 'ob-select ob-num', 'aria-label': 'Price grouping' }, price(step, 2), icon('chevron', 12)),
    ),
    columnsView([{ label: `Price ${quote}`, width: 100 }, { label: `Size ${base}`, width: 90, align: 'end' }, { label: '' }, { label: 'Total', width: 90, align: 'end' }]),
    h('div', { class: 'ob-order-book__side', role: 'rowgroup', 'aria-label': 'Asks' },
      asks.map(([p, s], i) => bookRowView({ side: 'ask', price: p, size: s, total: askTotals[i], depth: askTotals[i] / deepest, decimals })),
    ),
    h('div', { class: 'ob-order-book__spread' },
      h('span', { class: `ob-order-book__last ob-num ob-${direction(lastChange)}` }, last === null ? '—' : price(last, decimals)),
      h('span', { class: 'ob-spacer' }),
      h('span', { class: 'ob-order-book__spread-size ob-num' }, `Spread ${spread === null ? '—' : price(spread, decimals)}`),
    ),
    h('div', { class: 'ob-order-book__side', role: 'rowgroup', 'aria-label': 'Bids' },
      bids.map(([p, s], i) => bookRowView({ side: 'bid', price: p, size: s, total: bidTotals[i], depth: bidTotals[i] / deepest, decimals })),
    ),
    source === 'Aggregated' && mix
      ? h('footer', { class: 'ob-venue-mix' },
          h('div', { class: 'ob-venue-mix__bar' },
            venues.map((venue) => h('span', { class: 'ob-venue-mix__part', 'data-link': VENUE_COLOR[venue], style: `flex-grow: ${mix[venue] ?? 0}` })),
          ),
          h('div', { class: 'ob-venue-mix__legend' },
            venues.map((venue) =>
              h('span', { class: 'ob-venue-mix__item ob-num' }, h('span', { class: 'ob-venue-mix__dot', 'data-link': VENUE_COLOR[venue] }), `${venue} ${mix[venue] ?? 0}%`),
            ),
            h('span', { class: 'ob-muted' }, 'of visible depth'),
          ),
        )
      : h('div', { class: 'ob-spacer' }),
  );
}
