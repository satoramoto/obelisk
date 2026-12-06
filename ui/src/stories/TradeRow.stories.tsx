import type { Meta, StoryObj } from '@storybook/react-vite';
import { TradeRow } from '../components';
const meta = {
  title: 'Parts/Trade Row', component: TradeRow, tags: ['autodocs'],
  args: { side: 'buy', price: 97412.5, size: 0.0215, venue: 'CB', time: '15:30:42' },
  decorators: [Story => <div role="table" aria-label="Recent prints" style={{ width: 320 }}><Story /></div>],
  argTypes: { side: { control: 'inline-radio', options: ['buy', 'sell'] }, venue: { control: 'select', options: ['CB', 'KR', 'CDC', 'GT'] } },
  parameters: { docs: { description: { component: 'One exchange print, coloured by taker side. Large prints receive a background; the widget supplies the large-print classification.' } } },
} satisfies Meta<typeof TradeRow>;
export default meta;
type Story = StoryObj<typeof meta>;
export const Buy: Story = { tags: ['happy-path'] };
export const Sell: Story = { tags: ['happy-path'], args: { side: 'sell', venue: 'KR' } };
export const Large: Story = { tags: ['edge-case'], args: { size: 2.5022, large: true, venue: 'CDC' } };
export const SmallPrice: Story = { tags: ['edge-case'], args: { price: 0.000123, decimals: 6, size: 1000, venue: 'GT' } };
