// Widget/Market Strip: pinned markets across the top (Coinbase Advanced's strip). A click loads
// the market into the active link group; overflow scrolls sideways.
import { h } from '../../view';
import { tickerItemView, type TickerItemProps } from '../../parts/TickerItem/TickerItem.model';

export interface MarketStripProps {
  markets: TickerItemProps[];
  /** Whether the feeds are live; the lead dot goes muted when not. */
  live?: boolean;
  width?: number;
}

export function marketStripView({ markets, live = true, width }: MarketStripProps) {
  return h(
    'nav',
    { class: 'ob-market-strip', 'aria-label': 'Pinned markets', style: width ? `width: ${width}px` : undefined },
    h('div', { class: 'ob-market-strip__lead' }, h('span', { class: 'ob-market-strip__dot', 'data-live': live ? 'true' : 'false' }), 'Markets'),
    h('div', { class: 'ob-market-strip__items' }, markets.map(tickerItemView)),
  );
}
