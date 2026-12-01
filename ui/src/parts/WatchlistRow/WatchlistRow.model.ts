// A market in the Watchlist (Figma: Watchlist Row): initial, symbol and name, a sparkline, last
// and change. The selected row has bg/hover and an accent bar on its left edge.
import { h } from '../../view';
import { direction, percent, price } from '../../format';
import { sparklineView } from '../Sparkline/Sparkline.model';

export interface WatchlistRowProps {
  symbol: string;
  name: string;
  last: number;
  change: number;
  spark: number[];
  decimals?: number;
  selected?: boolean;
}

export function watchlistRowView({ symbol, name, last, change, spark, decimals = 2, selected = false }: WatchlistRowProps) {
  return h(
    'li',
    { class: 'ob-watchlist-row', 'aria-selected': selected ? 'true' : 'false', role: 'option' },
    h('span', { class: 'ob-watchlist-row__avatar', 'aria-hidden': 'true' }, symbol.charAt(0)),
    h('span', { class: 'ob-watchlist-row__name' },
      h('span', { class: 'ob-watchlist-row__symbol' }, symbol),
      h('span', { class: 'ob-watchlist-row__asset' }, name),
    ),
    h('span', { class: 'ob-spacer' }),
    sparklineView({ points: spark }),
    h('span', { class: 'ob-watchlist-row__quote ob-num' },
      h('span', { class: 'ob-watchlist-row__last' }, price(last, decimals)),
      h('span', { class: `ob-watchlist-row__change ob-${direction(change)}` }, percent(change)),
    ),
  );
}
