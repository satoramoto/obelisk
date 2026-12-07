import type { TradeHistoryProps, HistoryAccount } from '../widgets/TradeHistory/TradeHistory.model';
export const historyAccounts: HistoryAccount[] = [
  { venue: 'CB', name: 'Coinbase · Advanced + app', state: 'complete', lastSync: '2026-12-07 05:40:00', error: null },
  { venue: 'KR', name: 'Kraken', state: 'complete', lastSync: '2026-12-07 05:40:02', error: null },
];
export const historySample: TradeHistoryProps = {
  accounts: historyAccounts,
  rows: [
    { id: 'transaction:1', venue: 'CB', source: 'Coinbase app', side: 'buy', status: 'completed', at: '2026-12-07 05:30:00', base: 'BTC', quote: 'USD', quantity: '0.001234567890123456', price: null, fee: null, feeCurrency: 'USD', value: '123.45', valueKind: 'reported' },
    { id: 'fill:2', venue: 'KR', source: 'Kraken', side: 'sell', status: 'completed', at: '2026-12-06 17:25:12', base: 'ETH', quote: 'USD', quantity: '0.125', price: '3200.1234', fee: '0.4', feeCurrency: 'USD', value: '400.015425', valueKind: 'calculated' },
    { id: 'fill:1', venue: 'CB', source: 'Coinbase Advanced', side: 'buy', status: 'completed', at: '2026-12-05 09:12:05', base: 'SOL', quote: 'USD', quantity: '2.5', price: '210.12', fee: '0.0', feeCurrency: 'USD', value: '525.3', valueKind: 'calculated' },
  ],
};
export const historyDisconnected = historyAccounts.map(account => ({ ...account, state: 'not_connected', lastSync: null }));
