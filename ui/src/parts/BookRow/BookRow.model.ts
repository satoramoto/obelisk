// A price level in the Order Book (Figma: Book Row). The depth bar behind it is the level's
// cumulative size against the deepest level shown, drawn from the right.
import { h, vars } from '../../view';
import { price, size } from '../../format';

export type BookSide = 'ask' | 'bid';

export interface BookRowProps {
  side: BookSide;
  price: number;
  size: number;
  /** Cumulative size from the spread to this level. */
  total: number;
  /** total / the deepest total shown, 0 to 1. */
  depth: number;
  decimals?: number;
}

export function bookRowView(props: BookRowProps) {
  const { side, depth, decimals = 2 } = props;
  return h(
    'div',
    { class: 'ob-book-row ob-num', 'data-side': side, role: 'row', style: vars({ depth: `${(Math.max(0, Math.min(1, depth)) * 100).toFixed(1)}%` }) },
    h('span', { class: 'ob-book-row__price', role: 'cell' }, price(props.price, decimals)),
    h('span', { class: 'ob-book-row__size', role: 'cell' }, size(props.size)),
    h('span', { class: 'ob-spacer' }),
    h('span', { class: 'ob-book-row__total', role: 'cell' }, size(props.total)),
  );
}
