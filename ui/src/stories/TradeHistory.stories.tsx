import { useState, type MouseEvent, type FormEvent } from 'react';
import type { Meta, StoryObj } from '@storybook/react-vite';
import { expect, within, userEvent } from 'storybook/test';
import { TradeHistory } from '../components';
import { historySample, historyAccounts, historyDisconnected } from '../fixtures/history';
import type { TradeHistoryProps } from '../widgets/TradeHistory/TradeHistory.model';

function FilterExample(args: TradeHistoryProps) {
  const [venue, setVenue] = useState('All');
  const [side, setSide] = useState('All');
  const [query, setQuery] = useState('');
  const [page, setPage] = useState(1);
  const choose = (event: MouseEvent<HTMLDivElement>) => {
    const target = event.target as HTMLElement;
    const next = target.closest<HTMLButtonElement>('[data-history-page]');
    if (next && !next.disabled) return setPage(Number(next.dataset.historyPage));
    const tab = target.closest('[role=tab]');
    if (!tab) return;
    if (tab.closest('[role=tablist]')?.getAttribute('aria-label') === 'Venue') setVenue(tab.textContent!);
    else setSide(tab.textContent!);
    setPage(1);
  };
  const search = (event: FormEvent<HTMLDivElement>) => { setQuery((event.target as HTMLInputElement).value); setPage(1); };
  const rows = args.rows.filter(row => (venue === 'All' || row.venue === venue) && (side === 'All' || row.side === side.toLowerCase()) && `${row.base} ${row.quote}`.includes(query.toUpperCase()));
  return <div onClick={choose} onInput={search}><TradeHistory {...args} rows={rows.slice(page - 1, page)} total={rows.length} pages={Math.max(rows.length, 1)} page={page} venue={venue} side={side} query={query} /></div>;
}
const meta = {
  title: 'Widgets/Trade History', component: TradeHistory, tags: ['autodocs'], args: historySample,
  parameters: { layout: 'fullscreen', a11y: { test: 'error' }, docs: { description: { component: 'Your own buys and sells, across Coinbase Advanced, regular Coinbase app purchases and Kraken. Amounts remain exact strings. These stories use fictional data; Rails supplies saved account history in the Desk. Imports never place orders.' } } },
  argTypes: { venue: { control: 'select', options: ['All', 'CB', 'KR'] }, side: { control: 'select', options: ['All', 'Buy', 'Sell'] }, query: { control: 'text' } },
} satisfies Meta<typeof TradeHistory>;
export default meta;
type Story = StoryObj<typeof meta>;
export const Populated: Story = { tags: ['happy-path'], play: async ({ canvasElement }) => {
  const c = within(canvasElement);
  await expect(c.getByRole('table', { name: 'Private buy and sell history' })).toBeVisible();
  await expect(c.getByText('0.001234567890123456')).toBeVisible();
  await expect(c.getByText('Reported by Coinbase')).toBeVisible();
  await expect(c.getByText('0.0')).toBeVisible();
} };
export const NotConnected: Story = { tags: ['empty'], args: { rows: [], accounts: historyDisconnected }, play: async ({ canvasElement }) => {
  await expect(within(canvasElement).getByRole('heading', { name: 'Your history starts here' })).toBeVisible();
} };
export const NoTrades: Story = { tags: ['empty'], args: { rows: [] } };
export const Importing: Story = { tags: ['loading'], args: { rows: [], accounts: historyAccounts.map(a => ({ ...a, state: 'syncing', lastSync: null })) } };
export const ImportError: Story = { tags: ['error'], args: { accounts: [{ ...historyAccounts[0], state: 'failed', error: 'Coinbase app purchases: HTTP 503. Saved history is still available; the next import will retry.' }, historyAccounts[1]] }, play: async ({ canvasElement }) => {
  const c = within(canvasElement);
  await expect(c.getByText('Import needs attention')).toBeVisible();
  await expect(c.getByRole('table')).toBeVisible();
} };
export const PartialConnection: Story = { tags: ['edge-case'], args: { accounts: [historyAccounts[0], historyDisconnected[1]] } };
export const PendingPurchase: Story = { tags: ['edge-case'], args: { rows: [{ ...historySample.rows[0], status: 'pending' }] } };
export const Narrow: Story = { tags: ['responsive'], args: { width: 420, height: 900 } };
export const FilterAndPage: Story = { tags: ['interaction'], render: args => <FilterExample {...args} />, play: async ({ canvasElement }) => {
  const c = within(canvasElement);
  await userEvent.click(c.getByRole('button', { name: 'Next' }));
  await expect(c.getByText('3 records · Page 2 of 3')).toBeVisible();
  await userEvent.click(c.getByRole('tab', { name: 'CB' }));
  await expect(c.getByText('2 records · Page 1 of 2')).toBeVisible();
  await userEvent.type(c.getByRole('searchbox'), 'SOL');
  await expect(c.getByText('1 records · Page 1 of 1')).toBeVisible();
  await expect(c.getByText('Coinbase Advanced')).toBeVisible();
  await userEvent.click(c.getByRole('tab', { name: 'Sell' }));
  await expect(c.getByRole('heading', { name: 'No buys or sells to show' })).toBeVisible();
} };
