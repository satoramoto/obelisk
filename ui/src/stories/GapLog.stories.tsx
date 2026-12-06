import type { Meta, StoryObj } from '@storybook/react-vite';
import { GapLog } from '../components';
import { gapHours, gaps } from '../fixtures/sample';
const meta: Meta<typeof GapLog> = {
  title: 'Widgets/Gap Log',
  component: GapLog,
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Gap Log. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const GapLogPearl: StoryObj<typeof GapLog> = {
  tags: ["happy-path"],
  name: 'Gaps · PEARL',
  render: args => <GapLog {...args} />,
  args: {
    symbol: 'PEARL',
    gaps,
    hours: gapHours,
    width: 900,
    height: 420
  }
};
