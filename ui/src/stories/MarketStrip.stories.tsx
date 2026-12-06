import type { Meta, StoryObj } from '@storybook/react-vite';
import { MarketStrip } from '../components';
import { markets, strip } from '../fixtures/sample';
const meta: Meta<typeof MarketStrip> = {
  title: 'Widgets/Market Strip',
  component: MarketStrip,
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Market Strip. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const MarketStripLive: StoryObj<typeof MarketStrip> = {
  tags: ["happy-path"],
  name: 'Market Strip',
  render: args => <MarketStrip {...args} />,
  args: {
    markets: strip,
    width: 1400
  }
};
export const MarketStripStale: StoryObj<typeof MarketStrip> = {
  tags: ["edge-case"],
  name: 'Market Strip · feeds down',
  render: args => <MarketStrip {...args} />,
  args: {
    markets: markets.slice(0, 5),
    live: false
  }
};
