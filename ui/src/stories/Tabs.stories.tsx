import type { Meta, StoryObj } from '@storybook/react-vite';
import { Tabs } from '../components';
const meta: Meta<typeof Tabs> = {
  title: 'Parts/Tabs',
  component: Tabs,
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Tabs. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const TabRow: StoryObj<typeof Tabs> = {
  tags: ["happy-path"],
  name: 'Tabs',
  render: args => <Tabs {...args} />,
  args: {
    tabs: ['1m', '5m', '15m', '1H', '4H', '1D', '1W'],
    active: '1H',
    label: 'Interval'
  }
};
export const Unselected: StoryObj<typeof Tabs> = {
  tags: ['edge-case'], args: { tabs: ['CB', 'KR', 'CDC', 'GT'], label: 'Venue' },
};
export const SingleOption: StoryObj<typeof Tabs> = {
  tags: ['edge-case'], args: { tabs: ['All'], active: 'All', label: 'Markets' },
};
