import type { Meta, StoryObj } from '@storybook/react-vite';
import { RecentTrades } from '../components';
import { trades } from '../fixtures/sample';
const meta: Meta<typeof RecentTrades> = {
  title: 'Widgets/Recent Trades',
  component: RecentTrades,
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Recent Trades. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const RecentTradesAll: StoryObj<typeof RecentTrades> = {
  tags: ["happy-path"],
  name: 'Recent Trades',
  render: args => <RecentTrades {...args} />,
  args: {
    symbol: 'BTC-USD',
    base: 'BTC',
    quote: 'USD',
    trades
  }
};
export const RecentTradesLarge: StoryObj<typeof RecentTrades> = {
  tags: ["happy-path"],
  name: 'Recent Trades · ≥ $50k only',
  render: args => <RecentTrades {...args} />,
  args: {
    symbol: 'BTC-USD',
    base: 'BTC',
    quote: 'USD',
    trades,
    largeOnly: true
  }
};
export const Empty: StoryObj<typeof RecentTrades> = {
  tags: ['empty', 'edge-case'], args: { symbol: 'BTC-USD', base: 'BTC', quote: 'USD', trades: [], empty: 'No trades in the last 15 minutes.' },
};
export const NoLargePrints: StoryObj<typeof RecentTrades> = {
  tags: ['empty', 'edge-case'], args: { symbol: 'BTC-USD', base: 'BTC', quote: 'USD', trades: trades.slice(0, 2), largeOnly: true, largeAt: 1_000_000, empty: 'No prints meet this threshold.' },
};
