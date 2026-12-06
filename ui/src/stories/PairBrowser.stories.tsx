import type { Meta, StoryObj } from '@storybook/react-vite';
import { PairBrowser } from '../components';
import { pairs } from '../fixtures/sample';
const meta: Meta<typeof PairBrowser> = {
  title: 'Widgets/Pair Browser',
  component: PairBrowser,
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Pair Browser. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const PairBrowserSearching: StoryObj<typeof PairBrowser> = {
  tags: ["happy-path"],
  name: 'Pair Browser · searching',
  render: args => <PairBrowser {...args} />,
  args: {
    rows: pairs,
    query: 'sol',
    note: '3 of 2,431 pairs'
  }
};
export const PairBrowserEmpty: StoryObj<typeof PairBrowser> = {
  tags: ["empty"],
  name: 'Pair Browser · no match',
  render: args => <PairBrowser {...args} />,
  args: {
    rows: [],
    query: 'zzz',
    quote: 'All'
  }
};
