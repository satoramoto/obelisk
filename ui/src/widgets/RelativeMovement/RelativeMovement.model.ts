// Watched Coinbase USD markets against BTC, from the shared RelativeMovement calculation.
// Missing estimates remain missing; coverage counts adjacent observed minute returns.
import { h } from '../../view';
import { percent } from '../../format';
import { panelView, toolbarView, type PanelChrome } from '../../parts/Panel/Panel.model';
import { tabsView } from '../../parts/Tabs/Tabs.model';

export interface RelativeRow {
  symbol: string;
  status: string;
  relativeReturnPct: number | null;
  assetReturnPct: number | null;
  beta: number | null;
  correlation: number | null;
  coverage: number;
  observedFrom: string | null;
  observedTo: string | null;
}

export interface RelativeMovementProps extends PanelChrome {
  rows: RelativeRow[];
  period?: string;
  periods?: string[];
  width?: number;
  height?: number;
}

const HEADINGS = [
  ['Coin', 'Watched Coinbase USD market; timestamp is its last matched close in UTC.'],
  ['vs BTC', 'Change in the coin/BTC price ratio over matched endpoints. Positive means outperforming BTC.'],
  ['USD', 'Coin price change over the same observed endpoints.'],
  ['Beta', 'Sensitivity of minute returns to BTC; 1 means the same fitted sensitivity.'],
  ['Corr.', 'Correlation with BTC from −1 to 1, estimated from earlier matched minute returns.'],
  ['Coverage', 'Share of possible minute returns observed in both markets. Missing minutes are excluded.'],
];

export function relativeStatus(row: RelativeRow): string {
  if (row.status === 'insufficient_history') return 'Not enough history';
  if (row.status === 'constant_benchmark') return 'BTC unchanged';
  const at = row.observedTo ? `${row.observedTo.slice(11, 16)} UTC` : 'No matched closes';
  return row.status === 'stale' ? `Stale · ${at}` : at;
}

function change(value: number | null, primary = false) {
  const tone = value === null || value === 0 ? 'muted' : value < 0 ? 'down' : 'up';
  return h('td', { class: `ob-relative__change ob-${tone}${primary ? ' ob-relative__primary' : ''}` }, value === null ? '—' : percent(value));
}

export function relativeMovementView({ rows, period = '24H', periods = ['6H', '24H', '72H', '7D'], width = 630, height = 308, expanded, menu }: RelativeMovementProps) {
  return panelView({ title: 'Relative to BTC', width, height, expanded, menu },
    toolbarView(tabsView({ tabs: periods, active: period, label: 'Period' }),
      h('span', { class: 'ob-spacer' }), h('span', { class: 'ob-toolbar__note ob-relative__source' }, 'Coinbase · USD')),
    rows.length ? h('div', { class: 'ob-relative__scroll' },
      h('table', { class: 'ob-relative__table', 'aria-label': 'Coin performance relative to BTC' },
        h('thead', {}, h('tr', {}, HEADINGS.map(([label, title]) => h('th', { scope: 'col', title }, label)))),
        h('tbody', {}, rows.map((row) => h('tr', { 'data-status': row.status, title: row.observedFrom && row.observedTo ? `Observed ${row.observedFrom} to ${row.observedTo}` : 'No matched history' },
          h('th', { scope: 'row' }, h('span', { class: 'ob-relative__symbol ob-num' }, row.symbol), h('span', { class: 'ob-relative__status' }, relativeStatus(row))),
          change(row.relativeReturnPct, true), change(row.assetReturnPct),
          h('td', {}, row.beta === null ? '—' : row.beta.toFixed(2).replace('-', '−')),
          h('td', {}, row.correlation === null ? '—' : row.correlation.toFixed(2).replace('-', '−')),
          h('td', { class: row.coverage < 0.8 ? 'ob-relative__low' : 'ob-muted' }, `${(row.coverage * 100).toFixed(1)}%`),
        ))),
      )) : h('p', { class: 'ob-relative__empty' }, 'Watch BTC-USD and another Coinbase USD pair to compare their movement.'),
    h('footer', { class: 'ob-relative__footer' },
      h('span', {}, '+ vs BTC = outperforming · − = underperforming'),
      h('span', { class: 'ob-muted' }, 'Calculated by Obelisk · closed minutes only · gaps excluded')),
  );
}
