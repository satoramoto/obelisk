import type { Meta, StoryObj } from '@storybook/react-vite';
import { expect, within } from 'storybook/test';
import { PanelHeader } from '../components';
import { linkGroups } from '../parts/PanelHeader/PanelHeader.model';
import { watchlist } from '../fixtures/sample';
const meta = {
  title: 'Parts/Panel Header',
  component: PanelHeader,
  tags: ['autodocs'],
  args: {
    title: 'Order Book',
    symbol: 'BTC-USD',
    link: 'amber'
  },
  argTypes: {
    link: {
      control: 'select',
      options: linkGroups
    },
    expanded: {
      control: 'boolean'
    },
    title: {
      control: 'text'
    },
    symbol: {
      control: 'text'
    }
  },
  parameters: {
    docs: {
      description: {
        component: 'Shared widget title, market, link group and Expand/More controls. Rails delegates navigation through data-command; these stories expose each chrome state independently.'
      }
    }
  }
} satisfies Meta<typeof PanelHeader>;
export default meta;
type Story = StoryObj<typeof meta>;
export const Linked: Story = {
  tags: ['happy-path']
};
export const Unlinked: Story = {
  tags: ["happy-path"],
  args: {
    link: 'none'
  }
};
export const Expanded: Story = {
  tags: ["happy-path"],
  args: {
    expanded: true
  },
  play: async ({
    canvasElement
  }) => {
    await expect(within(canvasElement).getByRole('button', {
      name: 'Restore'
    })).toBeVisible();
  }
};
export const WithoutMarket: Story = {
  tags: ['edge-case'],
  args: {
    symbol: undefined,
    title: 'Watchlist'
  }
};
export const MenuOpen: Story = {
  tags: ["happy-path"],
  args: {
    menu: {
      markets: watchlist.map(row => row.symbol),
      linkable: true
    }
  },
  parameters: {
    docs: {
      description: {
        story: 'The market and link-group menu is open; Expand remains available.'
      }
    }
  },
  decorators: [Story => <div style={{
    minHeight: 350
  }}><Story /></div>]
};
