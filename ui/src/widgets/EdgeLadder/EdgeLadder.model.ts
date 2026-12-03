// Widget/Edge: one coin on every exchange's dollar market, side by side in USD, and the best route at
// each size: buy that many dollars of it on one exchange, walking its asks, and sell the same coins on
// another, walking its bids. Gross is before fees; net takes off both legs' taker fees, as the person
// set them. Read-only: it shows the edge, it trades nothing.
import { h } from '../../view';
import { bps, dollars, price } from '../../format';
import { panelView, toolbarView, columnsView, type PanelChrome } from '../../parts/Panel/Panel.model';
import { tabsView } from '../../parts/Tabs/Tabs.model';
import { venueTagView, type Venue } from '../../parts/VenueTag/VenueTag.model';
import type { LinkGroup } from '../../parts/PanelHeader/PanelHeader.model';

export interface EdgeVenue {
  venue: Venue;
  quote: string;
  /** Best bid and ask, in USD. */
  bid: number;
  ask: number;
  spreadBps: number;
  /** Dollars resting within 1% of the mid, each side. */
  bidDepth: number;
  askDepth: number;
  /** The quote is taken at par: no market gives its rate to USD. */
  par?: boolean;
}

export interface EdgeRoute {
  size: number;
  buy: Venue;
  sell: Venue;
  grossBps: number;
  /** Null when a venue's fee is not set. */
  netBps: number | null;
}

export interface EdgeLadderProps extends PanelChrome {
  symbol: string;
  venues: EdgeVenue[];
  /** The best route at each size; a size no two books are deep enough for is left out. */
  routes: EdgeRoute[];
  sizes?: number[];
  size?: number;
  decimals?: number;
  link?: LinkGroup;
  width?: number;
  height?: number;
}

function quoteNote(venue: EdgeVenue) {
  if (venue.quote === 'USD') return null;
  return h('span', { class: 'ob-edge__quote', title: venue.par ? `${venue.quote} taken at par: watch ${venue.quote}-USD for its rate` : `${venue.quote} at its USD rate` }, venue.par ? `${venue.quote}≈` : venue.quote);
}

function netView(net: number | null) {
  if (net === null) return h('span', { class: 'ob-muted' }, 'fee not set');
  return h('span', { class: `ob-num ob-${net > 0 ? 'up' : 'down'}` }, bps(net));
}

export function edgeLadderView({
  symbol, venues, routes, sizes = [1000, 5000, 25000, 100000], size = 1000, decimals = 4, link = 'amber', width = 1268, height = 470,
  expanded, menu,
}: EdgeLadderProps) {
  const bestBid = venues.length ? Math.max(...venues.map((v) => v.bid)) : 0;
  const bestAsk = venues.length ? Math.min(...venues.map((v) => v.ask)) : 0;
  const chosen = routes.find((route) => route.size === size);
  return panelView(
    { title: 'Edge', symbol, link, width, height, expanded, menu },
    toolbarView(
      tabsView({ tabs: sizes.map(dollars), active: dollars(size), label: 'Size' }),
      h('span', { class: 'ob-spacer' }),
      h('span', { class: 'ob-toolbar__note' }, 'USD · walked through each book · net of your fees'),
    ),
    columnsView([{ label: 'Venue', width: 90 }, { label: 'Bid', width: 90, align: 'end' }, { label: 'Ask', width: 90, align: 'end' }, { label: 'Spread', width: 70, align: 'end' }, { label: '' }, { label: 'Depth ±1% bid / ask', width: 140, align: 'end' }]),
    h('div', { class: 'ob-edge__venues', role: 'rowgroup' },
      venues.map((venue) =>
        h('div', { class: 'ob-edge__venue ob-num', role: 'row' },
          h('span', { class: 'ob-edge__name', role: 'cell' }, venueTagView({ venue: venue.venue }), quoteNote(venue)),
          h('span', { class: `ob-edge__price${venue.bid === bestBid ? ' ob-up' : ''}`, role: 'cell' }, price(venue.bid, decimals)),
          h('span', { class: `ob-edge__price${venue.ask === bestAsk ? ' ob-down' : ''}`, role: 'cell' }, price(venue.ask, decimals)),
          h('span', { class: 'ob-edge__spread', role: 'cell' }, bps(venue.spreadBps).replace('+', '')),
          h('span', { class: 'ob-spacer' }),
          h('span', { class: 'ob-edge__depth', role: 'cell' }, `${dollars(venue.bidDepth)} / ${dollars(venue.askDepth)}`),
        ),
      ),
    ),
    h('div', { class: 'ob-edge__route' },
      chosen
        ? [
          h('span', { class: 'ob-edge__legs' }, 'Buy ', venueTagView({ venue: chosen.buy }), ' sell ', venueTagView({ venue: chosen.sell }), ` · ${dollars(chosen.size)}`),
          h('span', { class: 'ob-spacer' }),
          h('span', { class: 'ob-edge__figure' }, h('span', { class: 'ob-muted' }, 'Gross '), h('span', { class: `ob-num ob-${chosen.grossBps > 0 ? 'up' : 'down'}` }, bps(chosen.grossBps))),
          h('span', { class: 'ob-edge__figure ob-edge__figure--net' }, h('span', { class: 'ob-muted' }, 'Net '), netView(chosen.netBps)),
        ]
        : h('span', { class: 'ob-muted' }, venues.length < 2 ? `Watch ${symbol} on two or more exchanges to compare them.` : `No two books are deep enough for ${dollars(size)}.`),
    ),
    h('ol', { class: 'ob-edge__sizes', 'aria-label': 'Best route by size' },
      sizes.map((each) => {
        const route = routes.find((r) => r.size === each);
        return h('li', { class: 'ob-edge__size ob-num', 'aria-current': each === size ? 'true' : undefined },
          h('span', { class: 'ob-edge__size-label' }, dollars(each)),
          route
            ? [
              h('span', { class: 'ob-edge__size-legs' }, `${route.buy} → ${route.sell}`),
              h('span', { class: `ob-${route.grossBps > 0 ? 'up' : 'down'}` }, bps(route.grossBps)),
              netView(route.netBps),
            ]
            : h('span', { class: 'ob-muted' }, 'too shallow'),
        );
      }),
    ),
  );
}
