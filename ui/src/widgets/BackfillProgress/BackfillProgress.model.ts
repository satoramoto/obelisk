import { icon } from '../../icons';
import { venueNames, type Venue } from '../../parts/VenueTag/VenueTag.model';
import { h } from '../../view';

type State = 'reading' | 'queued' | 'stopped' | 'complete';

export interface BackfillMarket {
  venue: Venue;
  pair: string;
  state: State;
  trades?: number;
  minutes?: number;
  error?: string;
}

export interface BackfillProgressProps {
  markets: BackfillMarket[];
  hours: number;
  open?: boolean;
  announcement?: string;
}

const labels: Record<State, string> = {
  reading: 'Reading',
  queued: 'Queued',
  stopped: 'Stopped',
  complete: 'Complete',
};

const number = new Intl.NumberFormat('en-US');

export function backfillMarketKey({ venue, pair }: BackfillMarket) {
  return `${venue}:${pair}`;
}

export function prioritizeBackfill(markets: BackfillMarket[], target: 'pair' | 'market', key: string) {
  const queued = markets.filter(({ state }) => state === 'queued');
  const matches = (market: BackfillMarket) => (target === 'pair' ? market.pair : backfillMarketKey(market)) === key;
  const ordered = [...queued.filter(matches), ...queued.filter((market) => !matches(market))];
  let next = 0;
  return markets.map((market) => market.state === 'queued' ? ordered[next++] : market);
}

function marketRow(market: BackfillMarket, position?: number) {
  const { venue, pair, state, trades, minutes, error } = market;
  return h('tr', { 'data-state': state },
    h('th', { scope: 'row' },
      h('span', { class: 'ob-num' }, pair),
      h('span', { class: 'ob-backfill__detail' }, venueNames[venue]),
    ),
    h('td', {},
      h('span', { class: 'ob-backfill__state' }, labels[state], position === undefined ? '' : ` · #${position}`),
      error && h('span', { class: 'ob-backfill__detail' }, error),
    ),
    h('td', { class: 'ob-num' }, trades === undefined ? '—' : number.format(trades)),
    h('td', { class: 'ob-num' }, minutes === undefined ? '—' : number.format(minutes)),
    h('td', {}, position !== undefined && position > 1 && h('form', {},
      h('button', {
        class: 'ob-button',
        type: 'submit',
        name: 'market',
        value: backfillMarketKey(market),
        'aria-label': `Prioritize ${pair} on ${venueNames[venue]}`,
      }, 'Prioritize'),
    )),
  );
}

export function backfillProgressView({ markets, hours, open, announcement }: BackfillProgressProps) {
  const complete = markets.filter(({ state }) => state === 'complete').length;
  const stopped = markets.filter(({ state }) => state === 'stopped').length;
  const pairs = [...new Set(markets.filter(({ state }) => state === 'queued').map(({ pair }) => pair))].sort();
  const positions = new Map<Venue, number>();

  return h('details', { class: 'ob-backfill', open },
    h('summary', { class: 'ob-button ob-backfill__trigger' },
      'Backfill',
      h('span', { class: 'ob-num ob-backfill__count', 'aria-label': `${complete} of ${markets.length} markets complete` }, `${complete}/${markets.length}`),
      icon('chevron', 14),
    ),
    h('section', { class: 'ob-backfill__panel', 'aria-labelledby': 'backfill-title' },
      h('div', { class: 'ob-backfill__overview' },
        h('div', { class: 'ob-backfill__line' },
          h('h2', { id: 'backfill-title' }, 'Trade backfill'),
          h('span', { class: 'ob-secondary' }, `Last ${hours} hours`),
        ),
        h('div', { class: 'ob-backfill__line' },
          h('span', {}, h('strong', { class: 'ob-num' }, `${complete} / ${markets.length}`), ' markets complete'),
          stopped > 0 && h('span', { class: 'ob-backfill__stopped' }, `${stopped} stopped`),
        ),
        h('progress', { value: complete, max: markets.length, 'aria-label': 'Markets complete' }),
      ),
      pairs.length > 0 && h('div', { class: 'ob-backfill__priority' },
        h('form', {},
          h('label', { for: 'backfill-pair' }, 'Prioritize pair'),
          h('select', { id: 'backfill-pair', name: 'pair', required: true },
            h('option', { value: '' }, 'Select a pair'),
            pairs.map((pair) => h('option', { value: pair }, pair)),
          ),
          h('button', { class: 'ob-button', type: 'submit', name: 'prioritize-pair' }, 'Move to front'),
        ),
        h('p', { class: 'ob-secondary' }, 'Moves queued markets to the front of their venue’s queue. Active reads continue.'),
        h('p', { class: 'ob-backfill__announcement', role: 'status' }, announcement),
      ),
      h('table', { 'aria-label': 'Backfill by market' },
        h('thead', {}, h('tr', {},
          ['Market', 'Status', 'Trades read', 'Minutes added', 'Queue action'].map((label) => h('th', { scope: 'col' }, label)),
        )),
        h('tbody', {}, markets.map((market) => {
          if (market.state !== 'queued') return marketRow(market);
          const position = (positions.get(market.venue) ?? 0) + 1;
          positions.set(market.venue, position);
          return marketRow(market, position);
        })),
      ),
    ),
  );
}
