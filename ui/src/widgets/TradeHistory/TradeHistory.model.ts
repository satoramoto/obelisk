import { h } from '../../view';
import { panelView, toolbarView, type PanelChrome } from '../../parts/Panel/Panel.model';
import { tabsView } from '../../parts/Tabs/Tabs.model';
import { venueTagView } from '../../parts/VenueTag/VenueTag.model';

/** Exact decimal strings from the account APIs. Never coerce these amounts to JS numbers. */
export interface HistoryRow {
  id: string; venue: 'CB' | 'KR'; source: string; side: string; status: string;
  at: string; base: string; quote: string; quantity: string;
  price: string | null; fee: string | null; feeCurrency: string;
  value: string | null; valueKind: string;
}
export interface HistoryAccount {
  venue: 'CB' | 'KR'; name: string; state: string; lastSync: string | null; error: string | null;
}
export interface TradeHistoryProps extends PanelChrome {
  rows: HistoryRow[]; accounts: HistoryAccount[]; total?: number; page?: number; pages?: number;
  venue?: string; side?: string; query?: string; width?: number; height?: number;
}
const STATES: Record<string, string> = { not_connected: 'Not connected', ready: 'Waiting for first import', syncing: 'Importing history…', complete: 'Up to date', failed: 'Import needs attention' };
const COLUMNS = ['Time (UTC)', 'Asset / value currency', 'Side / status', 'Quantity', 'Price', 'Fee', 'Value'];
export const HISTORY_NOTE = 'Imports on launch and every 5 minutes. Saved history stays available if an exchange is offline.';
export const VALUE_NOTE = 'Fill value = quantity × price before fees, calculated by Obelisk. Coinbase app value is its reported native amount. — means the source did not report a price or fee; 0 is a reported zero. Regular app purchases are not included in cost basis.';
export const SETUP_NOTE = 'Connect a read-only Coinbase CDP key for Advanced Trade and regular app purchases, or a Kraken key with Query Trades permission. Store keys in the Obelisk macOS Keychain entries, then restart the app. Trading and transfers stay disabled.';

function amount(value: string | null, currency: string, note?: string) {
  return h('td', { class: 'ob-history__amount' },
    h('span', { class: 'ob-num' }, value === null ? '—' : value),
    value !== null && h('small', {}, currency), note && h('small', {}, note));
}
function historyRow(row: HistoryRow) {
  return h('tr', { 'data-history-id': row.id },
    h('td', { class: 'ob-history__time ob-num' }, row.at),
    h('th', { scope: 'row' }, h('span', {}, row.base, ' / ', row.quote), h('small', {}, venueTagView({ venue: row.venue }), row.source)),
    h('td', {}, h('span', { class: row.side === 'buy' ? 'ob-up' : 'ob-down' }, row.side === 'buy' ? 'Buy' : 'Sell'), h('small', {}, row.status)),
    amount(row.quantity, row.base), amount(row.price, row.quote), amount(row.fee, row.feeCurrency),
    amount(row.value, row.quote, row.valueKind === 'reported' ? 'Reported by Coinbase' : 'Calculated · before fees'));
}
export function tradeHistoryView({ rows, accounts, total = rows.length, page = 1, pages = 1, venue = 'All', side = 'All', query = '', width = 1400, height = 800, expanded, menu }: TradeHistoryProps) {
  const connected = accounts.some(account => account.state !== 'not_connected');
  return panelView({ title: 'Buy & sell history', width, height, expanded, menu },
    toolbarView(tabsView({ tabs: ['All', 'CB', 'KR'], active: venue, label: 'Venue' }),
      tabsView({ tabs: ['All', 'Buy', 'Sell'], active: side, label: 'Side' }), h('span', { class: 'ob-spacer' }),
      h('label', { class: 'ob-search' }, h('span', {}, 'Currency'), h('input', { class: 'ob-search__input', type: 'search', placeholder: 'BTC, ETH, USD…', value: query, maxlength: 40, 'aria-label': 'Search history by currency' }))),
    h('div', { class: 'ob-history__body' },
      h('div', { class: 'ob-history__accounts', 'aria-label': 'History connections' }, accounts.map(account =>
        h('section', { class: 'ob-history__account', 'data-state': account.state, 'aria-label': account.name },
          h('h2', {}, venueTagView({ venue: account.venue }), account.name),
          h('p', { class: 'ob-history__state' }, STATES[account.state] || account.state),
          h('p', {}, account.lastSync ? `Last complete import ${account.lastSync} UTC` : 'No complete import yet'),
          account.error && h('p', { class: 'ob-history__error', role: 'status' }, account.error)))),
      h('p', { class: 'ob-history__note' }, HISTORY_NOTE),
      !connected && h('p', { class: 'ob-history__setup' }, SETUP_NOTE),
      rows.length ? h('div', { class: 'ob-history__scroll', tabindex: 0, role: 'region', 'aria-label': 'Scrollable buy and sell history' },
        h('table', { class: 'ob-history__table', 'aria-label': 'Private buy and sell history' },
          h('thead', {}, h('tr', {}, COLUMNS.map(label => h('th', { scope: 'col' }, label)))),
          h('tbody', {}, rows.map(historyRow)))) :
        h('div', { class: 'ob-history__empty', role: 'status' }, h('h2', {}, connected ? 'No buys or sells to show' : 'Your history starts here'),
          h('p', {}, connected ? 'Try another currency or filter. Your first import may still be running.' : 'Connect an exchange to bring your own purchases and sales into the Desk.')),
      h('footer', { class: 'ob-history__footer' }, h('span', {}, `${total} records · Page ${page} of ${pages}`),
        h('div', {}, h('button', { type: 'button', class: 'ob-tab', 'data-history-page': page - 1, disabled: page <= 1 }, 'Previous'),
          h('button', { type: 'button', class: 'ob-tab', 'data-history-page': page + 1, disabled: page >= pages }, 'Next'))),
      h('p', { class: 'ob-history__note' }, VALUE_NOTE)));
}
