import type { Meta, StoryObj } from '@storybook/react-vite';
import { expect, within } from 'storybook/test';
import { WatchlistRow } from '../components';
import { watchlist } from '../fixtures/sample';
const meta = {
  title: 'Parts/Watchlist Row', component: WatchlistRow, tags: ['autodocs'],
  args: watchlist[0],
  decorators: [Story => <ul role="listbox" aria-label="Watched markets" style={{ width: 300, padding: 0, margin: 0 }}><Story /></ul>],
  parameters: { docs: { description: { component: 'A selectable market with its last price, percentage change and sparkline. The containing watchlist owns selection.' } } },
} satisfies Meta<typeof WatchlistRow>;
export default meta;
type Story = StoryObj<typeof meta>;
export const Default: Story = { tags: ['happy-path'] };
export const Selected: Story = {
  tags: ['happy-path'], args: { selected: true },
  play: async ({ canvasElement }) => { await expect(within(canvasElement).getByRole('option')).toHaveAttribute('aria-selected', 'true'); },
};
export const Falling: Story = { tags: ['happy-path'], args: watchlist[2] };
export const WithoutHistory: Story = { tags: ['edge-case'], args: { spark: [] } };
