import type { Meta, StoryObj } from '@storybook/react-vite';
import { OrderBook } from '../components';
import { book } from '../fixtures/sample';
const meta: Meta<typeof OrderBook> = {
  title: 'Widgets/Order Book',
  component: OrderBook,
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Order Book. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const OrderBookAggregated: StoryObj<typeof OrderBook> = {
  tags: ["happy-path"],
  name: 'Order Book',
  render: args => <OrderBook {...args} />,
  args: {
    ...book,
    source: 'Aggregated'
  }
};
export const OrderBookOneVenue: StoryObj<typeof OrderBook> = {
  tags: ["happy-path"],
  name: 'Order Book · Coinbase only',
  render: args => <OrderBook {...args} />,
  args: {
    ...book,
    source: 'CB'
  }
};
export const Empty: StoryObj<typeof OrderBook> = {
  tags: ['empty', 'edge-case'], args: { ...book, asks: [], bids: [], last: null, mix: undefined },
};
export const OneSided: StoryObj<typeof OrderBook> = {
  tags: ['edge-case'], args: { ...book, asks: [], mix: undefined },
};
export const CrossedVenues: StoryObj<typeof OrderBook> = {
  tags: ['edge-case'], args: { ...book, asks: [[97410, 1]], bids: [[97412, 1]], mix: undefined },
  parameters: { docs: { description: { story: 'A negative aggregated spread is displayed as observed when venue prices cross.' } } },
};
