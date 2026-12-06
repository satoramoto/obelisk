import type { Meta, StoryObj } from '@storybook/react-vite';
import { PriceChart } from '../components';
import { sampleCandles } from '../fixtures/sample';
const candles = sampleCandles();
const meta: Meta<typeof PriceChart> = {
  title: 'Widgets/Price Chart',
  component: PriceChart,
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Price Chart. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const PriceChartAggregated: StoryObj<typeof PriceChart> = {
  tags: ["happy-path"],
  name: 'Price Chart',
  render: args => <PriceChart {...args} />,
  args: {
    symbol: 'BTC-USD',
    candles,
    interval: '1H',
    source: 'Aggregated',
    link: 'amber'
  }
};
export const PriceChartOneVenue: StoryObj<typeof PriceChart> = {
  tags: ["happy-path"],
  name: 'Price Chart · one venue, 4H',
  render: args => <PriceChart {...args} />,
  args: {
    symbol: 'BTC-USD',
    candles: candles.slice(-40),
    interval: '4H',
    source: 'Kraken',
    link: 'amber'
  }
};
export const Empty: StoryObj<typeof PriceChart> = {
  tags: ['empty', 'edge-case'], args: { symbol: 'BTC-USD', candles: [], empty: 'No trades saved for this market yet.' },
};
export const SingleCandle: StoryObj<typeof PriceChart> = {
  tags: ['edge-case'], args: { symbol: 'BTC-USD', candles: candles.slice(0, 1) },
};
