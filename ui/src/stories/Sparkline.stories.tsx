import type { Meta, StoryObj } from '@storybook/react-vite';
import { Sparkline } from '../components';
const meta = {
  title: 'Parts/Sparkline',
  component: Sparkline,
  tags: ['autodocs'],
  args: {
    points: [1, 2, 1, 4, 3, 6]
  },
  parameters: {
    docs: {
      description: {
        component: 'Compact observed history. The flat, single-point and missing-history stories protect zero-range and incomplete inputs.'
      }
    }
  }
} satisfies Meta<typeof Sparkline>;
export default meta;
type Story = StoryObj<typeof meta>;
export const Rising: Story = {
  tags: ['happy-path']
};
export const Falling: Story = {
  tags: ["happy-path"],
  args: {
    points: [6, 5, 3, 4, 2, 1]
  }
};
export const Flat: Story = {
  tags: ['edge-case'],
  args: {
    points: [3, 3, 3, 3]
  }
};
export const SinglePoint: Story = {
  tags: ['edge-case'],
  args: {
    points: [3]
  }
};
export const Empty: Story = {
  tags: ['empty'],
  args: {
    points: []
  }
};
