// One market in the Market Strip (Figma: Ticker Item): symbol and change over the last price.
import { h } from '../../view';
import { direction, percent, price } from '../../format';

export interface TickerItemProps {
  symbol: string;
  last: number;
  change: number;
  decimals?: number;
}

export function tickerItemView({ symbol, last, change, decimals = 2 }: TickerItemProps) {
  return h(
    'div',
    { class: 'ob-ticker-item' },
    h('div', { class: 'ob-ticker-item__top' },
      h('span', { class: 'ob-ticker-item__symbol' }, symbol),
      h('span', { class: `ob-num ob-${direction(change)}` }, percent(change)),
    ),
    h('span', { class: 'ob-ticker-item__last ob-num' }, price(last, decimals)),
  );
}
