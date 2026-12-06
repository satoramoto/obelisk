import type { Meta, StoryObj } from '@storybook/react-vite';
import { Watchlist } from '../components';
import { watchlist } from '../fixtures/sample';
const meta: Meta<typeof Watchlist> = {
  title: 'Widgets/Watchlist',
  component: Watchlist,
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Watchlist. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const WatchlistFavorites: StoryObj<typeof Watchlist> = {
  tags: ["happy-path"],
  name: 'Watchlist',
  render: args => <Watchlist {...args} />,
  args: {
    rows: watchlist,
    selected: 'BTC-USD',
    list: 'Favorites'
  }
};
export const WatchlistSearch: StoryObj<typeof Watchlist> = {
  tags: ["happy-path"],
  name: 'Watchlist · searching',
  render: args => <Watchlist {...args} />,
  args: {
    rows: watchlist,
    selected: 'BTC-USD',
    query: 'eth'
  }
};
export const WatchlistNoMatch: StoryObj<typeof Watchlist> = {
  tags: ["empty"],
  name: 'Watchlist · no match',
  render: args => <Watchlist {...args} />,
  args: {
    rows: watchlist,
    query: 'pepe'
  }
};
