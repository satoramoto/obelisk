import type { Meta, StoryObj } from '@storybook/react-vite';
import { expect, within } from 'storybook/test';
import { TransitionMatrix } from '../components';
import { transitionRows, emptyTransitionRows } from '../fixtures/markov';
const meta = {
  title: 'Parts/Transition Matrix',
  component: TransitionMatrix,
  tags: ['autodocs'],
  args: {
    rows: transitionRows,
    current: 'underperforming'
  },
  parameters: {
    a11y: {
      test: 'error'
    },
    docs: {
      description: {
        component: 'Each row conditions on the current state and each column is the next state. Counts are the observations behind the percentages. Unobserved rows have null probabilities, not zeros.'
      }
    }
  }
} satisfies Meta<typeof TransitionMatrix>;
export default meta;
type Story = StoryObj<typeof meta>;
export const Observed: Story = {
  tags: ['happy-path']
};
export const Unobserved: Story = {
  tags: ['edge-case'],
  args: {
    rows: emptyTransitionRows,
    current: null
  },
  play: async ({
    canvasElement
  }) => {
    await expect(within(canvasElement).getAllByText('—')).toHaveLength(9);
  }
};
