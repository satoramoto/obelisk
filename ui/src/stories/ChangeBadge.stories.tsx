import type { Meta, StoryObj } from '@storybook/react-vite';
import { ChangeBadge } from '../components';
const meta = {
  title: 'Parts/Change Badge',
  component: ChangeBadge,
  tags: ['autodocs'],
  args: {
    change: 2.41
  },
  argTypes: {
    change: {
      control: 'number'
    }
  },
  parameters: {
    docs: {
      description: {
        component: 'Signed percentage change. Zero retains a visible value without a positive or negative sign.'
      }
    }
  }
} satisfies Meta<typeof ChangeBadge>;
export default meta;
type Story = StoryObj<typeof meta>;
export const Positive: Story = {
  tags: ['happy-path']
};
export const Negative: Story = {
  tags: ["happy-path"],
  args: {
    change: -2.41
  }
};
export const Zero: Story = {
  tags: ['edge-case'],
  args: {
    change: 0
  }
};
