import type { Meta, StoryObj } from '@storybook/react-vite';
import { PositionsBalances } from '../components';
const meta: Meta<typeof PositionsBalances> = {
  title: 'Widgets/Positions and Balances',
  component: PositionsBalances,
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Positions and Balances. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const PositionsReadOnly: StoryObj<typeof PositionsBalances> = {
  tags: ["happy-path"],
  name: 'Positions & Balances (v2 slot)',
  render: args => <PositionsBalances {...args} />,
  args: {
    tab: 'Positions'
  }
};
