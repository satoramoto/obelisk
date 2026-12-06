import type { Meta, StoryObj } from '@storybook/react-vite';
import { TickerItem } from '../components';
const meta = {
  title: 'Parts/Ticker Item', component: TickerItem, tags: ['autodocs'],
  args: { symbol: 'BTC-USD', last: 97412.5, change: 2.41 },
  parameters: { docs: { description: { component: 'A symbol, last price and percentage change in the market strip. Zero is a measured unchanged price, not missing data.' } } },
} satisfies Meta<typeof TickerItem>;
export default meta;
type Story = StoryObj<typeof meta>;
export const Rising: Story = { tags: ['happy-path'] };
export const Falling: Story = { tags: ['happy-path'], args: { change: -2.41 } };
export const Unchanged: Story = { tags: ['edge-case'], args: { change: 0 } };
export const SmallPrice: Story = { tags: ['edge-case'], args: { symbol: 'EXAMPLE-USD', last: 0.000123, decimals: 6 } };
