import type { Meta, StoryObj } from '@storybook/react-vite';
import { expect, within } from 'storybook/test';
import { AppBar } from '../components';
const meta = {
  title: 'Widgets/App Bar',
  component: AppBar,
  tags: ['autodocs'],
  args: {
    layouts: ['Desk', 'Arbitrage', 'Markov'],
    layout: 'Desk',
    connected: ['CB', 'KR', 'CDC', 'GT'],
    editing: false,
    initial: 'S'
  },
  argTypes: {
    layout: {
      control: 'select',
      options: ['Desk', 'Arbitrage', 'Markov']
    },
    connected: {
      control: 'check',
      options: ['CB', 'KR', 'CDC', 'GT']
    },
    editing: {
      control: 'boolean'
    }
  },
  parameters: {
    layout: 'fullscreen',
    docs: {
      description: {
        component: 'The application header composes the shared Tabs and icon primitives. Feed availability and editing are independent states. Layout navigation is owned by the Desk controller.'
      }
    }
  }
} satisfies Meta<typeof AppBar>;
export default meta;
type Story = StoryObj<typeof meta>;
export const Connected: Story = {
  tags: ['happy-path'],
  play: async ({
    canvasElement
  }) => {
    const c = within(canvasElement);
    await expect(c.getByText('Live')).toBeVisible();
    await expect(c.getByRole('tab', {
      name: 'Desk'
    })).toHaveAttribute('aria-selected', 'true');
  }
};
export const Partial: Story = {
  tags: ['edge-case'],
  args: {
    connected: ['CB', 'CDC']
  },
  play: async ({
    canvasElement
  }) => {
    await expect(within(canvasElement).getByText('Partial')).toBeVisible();
  }
};
export const Disconnected: Story = {
  tags: ['error'],
  args: {
    connected: []
  },
  parameters: {
    docs: {
      description: {
        story: 'All feeds are unavailable. The app remains read-only and names every disconnected venue.'
      }
    }
  },
  play: async ({
    canvasElement
  }) => {
    const c = within(canvasElement);
    await expect(c.getByText('Offline')).toBeVisible();
    await expect(c.getByText('· CB× · KR× · CDC× · GT×')).toBeVisible();
  }
};
export const Editing: Story = {
  tags: ['edge-case'],
  args: {
    editing: true
  },
  play: async ({
    canvasElement
  }) => {
    await expect(within(canvasElement).getByRole('button', {
      name: 'Done'
    })).toHaveAttribute('aria-pressed', 'true');
  }
};
