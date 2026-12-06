import type { Meta, StoryObj } from '@storybook/react-vite';
import { expect, within } from 'storybook/test';
import { RelativeMatrix } from '../components';
import { markovSample } from '../fixtures/markov';
const meta = {
  title: 'Parts/Relative Matrix',
  component: RelativeMatrix,
  tags: ['autodocs'],
  args: {
    symbols: markovSample.symbols,
    matrix: markovSample.matrix,
    asset: markovSample.asset,
    benchmark: markovSample.benchmark
  },
  parameters: {
    a11y: {
      test: 'error'
    },
    docs: {
      description: {
        component: 'Row minus column log return in basis points at one shared candle boundary. Selectable cells identify both markets. The diagonal is disabled; missing is distinct from zero.'
      }
    }
  }
} satisfies Meta<typeof RelativeMatrix>;
export default meta;
type Story = StoryObj<typeof meta>;
export const Selected: Story = {
  tags: ['happy-path'],
  play: async ({
    canvasElement
  }) => {
    const c = within(canvasElement);
    await expect(c.getByRole('button', {
      name: 'ETH-USD versus BTC-USD: −16.0 log bp'
    })).toHaveAttribute('aria-pressed', 'true');
    await expect(c.getByRole('button', {
      name: 'BTC-USD versus BTC-USD: 0.0 log bp'
    })).toBeDisabled();
  }
};
export const MissingCandle: Story = {
  tags: ['edge-case'],
  play: async ({
    canvasElement
  }) => {
    await expect(within(canvasElement).getByRole('button', {
      name: 'PEARL-USD versus BTC-USD: missing'
    })).toHaveTextContent('—');
  }
};
export const Empty: Story = {
  tags: ['empty'],
  args: {
    symbols: [],
    matrix: [],
    asset: null,
    benchmark: null
  }
};
