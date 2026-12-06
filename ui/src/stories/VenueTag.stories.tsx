import type { Meta, StoryObj } from '@storybook/react-vite';
import { VenueTag } from '../components';
import { venues } from '../parts/VenueTag/VenueTag.model';
const meta = {
  title: 'Parts/Venue Tag',
  component: VenueTag,
  tags: ['autodocs'],
  args: {
    venue: 'CB'
  },
  argTypes: {
    venue: {
      control: 'select',
      options: venues
    }
  },
  parameters: {
    docs: {
      description: {
        component: 'Canonical exchange abbreviation with its full name as the accessible title. Reused wherever a figure needs its source.'
      }
    }
  }
} satisfies Meta<typeof VenueTag>;
export default meta;
type Story = StoryObj<typeof meta>;
export const Coinbase: Story = {
  tags: ['happy-path']
};
export const Kraken: Story = {
  tags: ["happy-path"],
  args: {
    venue: 'KR'
  }
};
export const CryptoCom: Story = {
  tags: ["happy-path"],
  args: {
    venue: 'CDC'
  }
};
export const Gate: Story = {
  tags: ["happy-path"],
  args: {
    venue: 'GT'
  }
};
