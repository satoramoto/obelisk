import type { Meta, StoryObj } from '@storybook/react-vite';
import { BookLean } from '../components';
import { leads, leanRows } from '../fixtures/sample';
const meta: Meta<typeof BookLean> = {
  title: 'Widgets/Book Lean',
  component: BookLean,
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Book Lean. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const BookLeanPearl: StoryObj<typeof BookLean> = {
  tags: ["happy-path"],
  name: 'Lean · PEARL',
  render: args => <BookLean {...args} />,
  args: {
    symbol: 'PEARL',
    rows: leanRows,
    leads
  }
};
