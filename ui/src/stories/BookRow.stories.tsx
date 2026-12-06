import type { Meta, StoryObj } from '@storybook/react-vite';
import { BookRow } from '../components';
const meta = {
  title: 'Parts/Book Row', component: BookRow, tags: ['autodocs'],
  args: { side: 'ask', price: 97412.5, size: 0.4821, total: 3.219, depth: 0.4 },
  decorators: [Story => <div role="table" aria-label="Order book levels" style={{ width: 320 }}><Story /></div>],
  argTypes: { side: { control: 'inline-radio', options: ['ask', 'bid'] }, depth: { control: { type: 'range', min: 0, max: 1, step: 0.1 } } },
  parameters: { docs: { description: { component: 'One order-book level. The depth bar is cumulative size divided by the deepest displayed level; its width is clamped to 0–100%.' } } },
} satisfies Meta<typeof BookRow>;
export default meta;
type Story = StoryObj<typeof meta>;
export const Ask: Story = { tags: ['happy-path'] };
export const Bid: Story = { tags: ['happy-path'], args: { side: 'bid' } };
export const ZeroDepth: Story = { tags: ['edge-case'], args: { size: 0, total: 0, depth: 0 } };
export const FullDepth: Story = { tags: ['edge-case'], args: { depth: 1 } };
export const ClampedDepth: Story = { tags: ['edge-case'], args: { depth: 1.5 } };
