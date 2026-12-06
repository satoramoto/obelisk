import type { Meta, StoryObj } from '@storybook/react-vite';
import { StateTag } from '../components';
const meta = {
  title: 'Parts/State Tag',
  component: StateTag,
  tags: ['autodocs'],
  args: {
    state: 'tracking'
  },
  argTypes: {
    state: {
      control: 'select',
      options: ['underperforming', 'tracking', 'outperforming', null]
    }
  },
  parameters: {
    a11y: {
      test: 'error'
    },
    docs: {
      description: {
        component: 'Names the relative state independently of colour. Missing means no observed return; it is never treated as tracking.'
      }
    }
  }
} satisfies Meta<typeof StateTag>;
export default meta;
type Story = StoryObj<typeof meta>;
export const Tracking: Story = {
  tags: ['happy-path']
};
export const Underperforming: Story = {
  tags: ["happy-path"],
  args: {
    state: 'underperforming'
  }
};
export const Outperforming: Story = {
  tags: ["happy-path"],
  args: {
    state: 'outperforming'
  }
};
export const Missing: Story = {
  tags: ['edge-case'],
  args: {
    state: null
  }
};
