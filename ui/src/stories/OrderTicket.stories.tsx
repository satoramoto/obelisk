import type { Meta, StoryObj } from '@storybook/react-vite';
import { OrderTicket } from '../components';
const meta: Meta<typeof OrderTicket> = {
  title: 'Widgets/Order Ticket',
  component: OrderTicket,
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Order Ticket. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const OrderTicketReserved: StoryObj<typeof OrderTicket> = {
  tags: ["happy-path"],
  name: 'Order Ticket (v2 slot)',
  render: args => <OrderTicket {...args} />,
  args: {
    symbol: 'BTC-USD',
    base: 'BTC',
    quote: 'USD',
    last: 97412.5
  }
};
