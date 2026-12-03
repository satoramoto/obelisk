// Widget/Pair Browser: every pair Coinbase, Kraken and Crypto.com list, to pick the ones the feeds
// watch. Each row names the venues that list the pair and a Watch toggle; nothing is streamed until
// a pair is watched. The catalog is large, so the rows come already searched and trimmed: the model
// draws what it is given, and `note` says how many there are in all.
import { h } from '../../view';
import { icon } from '../../icons';
import { panelView, toolbarView, columnsView } from '../../parts/Panel/Panel.model';
import { tabsView } from '../../parts/Tabs/Tabs.model';
import { venueTagView, type Venue } from '../../parts/VenueTag/VenueTag.model';

export interface PairBrowserRow {
  symbol: string;
  name: string;
  venues: Venue[];
  watched: boolean;
}

export interface PairBrowserProps {
  rows: PairBrowserRow[];
  query?: string;
  quote?: string;
  quotes?: string[];
  note?: string;
  width?: number;
  height?: number;
}

function pairRowView({ symbol, name, venues, watched }: PairBrowserRow) {
  return h('li', { class: 'ob-pair-row', 'data-pair': symbol },
    h('span', { class: 'ob-watchlist-row__avatar', 'aria-hidden': 'true' }, symbol[0]),
    h('span', { class: 'ob-watchlist-row__name' },
      h('span', { class: 'ob-watchlist-row__symbol' }, symbol),
      h('span', { class: 'ob-watchlist-row__asset' }, name),
    ),
    h('span', { class: 'ob-spacer' }),
    h('span', { class: 'ob-pair-row__venues' }, venues.map((venue) => venueTagView({ venue }))),
    h('button', { type: 'button', class: 'ob-pair-row__watch', 'aria-pressed': String(watched), 'aria-label': `${watched ? 'Stop watching' : 'Watch'} ${symbol}` },
      watched ? 'Watching' : 'Watch'),
  );
}

export function pairBrowserView({
  rows, query = '', quote = 'USD', quotes = ['USD', 'USDC', 'USDT', 'EUR', 'BTC', 'All'], note, width = 560, height = 640,
}: PairBrowserProps) {
  return panelView(
    { title: 'Add markets', width, height, actions: false },
    h('div', { class: 'ob-watchlist__search' },
      h('label', { class: 'ob-search' },
        icon('search', 14),
        h('input', { type: 'search', class: 'ob-search__input', placeholder: 'Search pairs', value: query || undefined, 'aria-label': 'Search pairs' }),
      ),
      h('button', { type: 'button', class: 'ob-pair-browser__done' }, 'Done'),
    ),
    toolbarView(tabsView({ tabs: quotes, active: quote, label: 'Quote' }), h('span', { class: 'ob-spacer' }), note && h('span', { class: 'ob-toolbar__note' }, note)),
    columnsView([{ label: 'Pair', width: 160 }, { label: '' }, { label: 'Venues', width: 110 }, { label: '', width: 84 }]),
    rows.length
      ? h('ul', { class: 'ob-pair-browser__rows', 'aria-label': 'Pairs' }, rows.map(pairRowView))
      : h('p', { class: 'ob-empty' }, query ? `No pairs match “${query}”.` : 'No pairs listed yet: the feeds read each exchange’s catalog when they start.'),
  );
}
