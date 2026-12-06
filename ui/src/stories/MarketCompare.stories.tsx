import type { Meta, StoryObj } from '@storybook/react-vite';
import { MarketCompare } from '../components';
import { compare } from '../fixtures/sample';
const meta: Meta<typeof MarketCompare> = {
  title: 'Widgets/Market Compare',
  component: MarketCompare,
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Market Compare. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const MarketCompare24H: StoryObj<typeof MarketCompare> = {
  tags: ["happy-path"],
  name: 'Market Compare',
  render: args => <MarketCompare {...args} />,
  args: {
    series: compare,
    period: '24H'
  }
};
export const Empty: StoryObj<typeof MarketCompare> = { tags: ['empty', 'edge-case'], args: { series: [] } };
export const Flat: StoryObj<typeof MarketCompare> = { tags: ['edge-case'], args: { series: [{ label: 'BTC-USD', points: [0, 0, 0], color: 'amber' }] } };
