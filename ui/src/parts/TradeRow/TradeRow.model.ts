// A print in Recent Trades (Figma: Trade Row): price toned by the taker's side, size, venue, time.
// A large print (at or over the widget's threshold) gets its side's subtle fill.
import { h } from '../../view';
import { price, size } from '../../format';
import { venueTagView, type Venue } from '../VenueTag/VenueTag.model';

export type TradeSide = 'buy' | 'sell';

export interface TradeRowProps {
  side: TradeSide;
  price: number;
  size: number;
  venue: Venue;
  /** HH:MM:SS, in the viewer's zone. */
  time: string;
  large?: boolean;
  decimals?: number;
}

export function tradeRowView(props: TradeRowProps) {
  const { side, venue, time, large = false, decimals = 2 } = props;
  return h(
    'div',
    { class: 'ob-trade-row ob-num', 'data-side': side, 'data-large': large ? 'true' : undefined, role: 'row' },
    h('span', { class: 'ob-trade-row__price', role: 'cell' }, price(props.price, decimals)),
    h('span', { class: 'ob-trade-row__size', role: 'cell' }, size(props.size)),
    h('span', { class: 'ob-spacer' }),
    venueTagView({ venue }),
    h('span', { class: 'ob-trade-row__time', role: 'cell' }, time),
  );
}
