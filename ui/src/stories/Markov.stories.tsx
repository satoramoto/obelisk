import { useState, type MouseEvent } from 'react';
import type { Meta, StoryObj } from '@storybook/react-vite';
import { expect, within, userEvent } from 'storybook/test';
import { Markov } from '../components';
import type { MarkovProps } from '../widgets/Markov/Markov.model';
import { markovSample, emptyChain, staleChain, sparseChain, missingMatrix, relativeMatrix } from '../fixtures/markov';

// Rails owns navigation and querying. This harness supplies a deterministic response for pair
// selection so the same buttons can be exercised without network calls in Storybook and CI.
function SelectionExample(args: MarkovProps) {
  const [selection, setSelection] = useState({
    asset: args.asset,
    benchmark: args.benchmark
  });
  const choose = (event: MouseEvent<HTMLDivElement>) => {
    const button = (event.target as HTMLElement).closest<HTMLButtonElement>('[data-markov-asset]');
    if (button && !button.disabled) setSelection({
      asset: button.dataset.markovAsset!,
      benchmark: button.dataset.markovBenchmark!
    });
  };
  return <div onClick={choose}><Markov {...args} {...selection} chain={selection.asset === args.asset && selection.benchmark === args.benchmark ? args.chain : emptyChain} /></div>;
}
const meta = {
  title: 'Widgets/Markov',
  component: Markov,
  tags: ['autodocs'],
  args: markovSample,
  parameters: {
    layout: 'fullscreen',
    a11y: {
      test: 'error'
    },
    docs: {
      description: {
        component: 'First-order relative-return chains. Select a row/column comparison; the Rails Desk loads that pair’s history. Probabilities are observed counts, not validated forecasts. The story harness returns a missing-history response when another pair is selected.'
      }
    }
  },
  argTypes: {
    venue: {
      control: 'select',
      options: ['CB', 'KR', 'CDC', 'GT']
    },
    interval: {
      control: 'select',
      options: ['1m', '5m', '15m', '1H', '4H', '1D']
    },
    window: {
      control: 'select',
      options: ['24H', '7D', '30D']
    },
    band: {
      control: 'select',
      options: ['0bp', '5bp', '10bp', '25bp', '50bp']
    },
    matrix: {
      control: 'object'
    },
    chain: {
      control: 'object'
    },
    width: {
      control: {
        type: 'range',
        min: 1100,
        max: 1904,
        step: 20
      }
    },
    height: {
      control: {
        type: 'range',
        min: 700,
        max: 1000,
        step: 20
      }
    }
  }
} satisfies Meta<typeof Markov>;
export default meta;
type Story = StoryObj<typeof meta>;
export const Populated: Story = {
  tags: ['happy-path'],
  play: async ({
    canvasElement
  }) => {
    const c = within(canvasElement);
    await expect(c.getByRole('heading', {
      name: 'ETH-USD / BTC-USD'
    })).toBeVisible();
    await expect(c.getByRole('table', {
      name: 'Markov transition probabilities'
    })).toBeVisible();
  }
};
export const SelectPair: Story = {
  tags: ['interaction'],
  render: args => <SelectionExample {...args} />,
  play: async ({
    canvasElement,
    step
  }) => {
    const c = within(canvasElement);
    await step('Inspect a different ordered pair', async () => {
      await userEvent.click(c.getByRole('button', {
        name: 'PEARL-USD versus BTC-USD: missing'
      }));
      await expect(c.getByRole('heading', {
        name: 'PEARL-USD / BTC-USD'
      })).toBeVisible();
      await expect(c.getByText('No observed state yet')).toBeVisible();
    });
  }
};
export const EmptyWatchlist: Story = {
  tags: ['empty', 'edge-case'],
  args: {
    symbols: [],
    matrix: [],
    asset: null,
    benchmark: null,
    chain: null
  },
  play: async ({
    canvasElement
  }) => {
    await expect(within(canvasElement).getByRole('status')).toHaveTextContent('Watch at least two markets');
  }
};
export const MissingHistory: Story = {
  tags: ['edge-case'],
  args: {
    chain: emptyChain,
    matrix: missingMatrix
  },
  play: async ({
    canvasElement
  }) => {
    const c = within(canvasElement);
    await expect(c.getByText('0.0% coverage')).toBeVisible();
    await expect(within(c.getByRole('table', {
      name: 'Markov transition probabilities'
    })).getAllByText('—')).toHaveLength(9);
  }
};
export const StaleFeed: Story = {
  tags: ['error', 'edge-case'],
  args: {
    chain: staleChain,
    matrix: missingMatrix
  },
  parameters: {
    docs: {
      description: {
        story: 'Feed outage: the newest snapshot cells remain missing while the last observed chain is explicitly stale.'
      }
    }
  },
  play: async ({
    canvasElement
  }) => {
    await expect(within(canvasElement).getByText(/Stale · Last observed close/)).toBeVisible();
  }
};
export const SparseTransitions: Story = {
  tags: ['edge-case'],
  args: {
    chain: sparseChain,
    matrix: relativeMatrix([0, 0, null, null])
  },
  parameters: {
    docs: {
      description: {
        story: 'One transition can produce 100%; sample counts remain prominent and unseen rows stay blank.'
      }
    }
  }
};
export const InvalidSelection: Story = {
  tags: ['error'],
  args: {
    asset: 'BTC-USD',
    benchmark: 'BTC-USD',
    chain: null
  },
  play: async ({
    canvasElement
  }) => {
    await expect(within(canvasElement).getByRole('alert')).toHaveTextContent('Choose two different markets');
  }
};

export const ReadingGuide: Story = {
  tags: ['happy-path'],
  args: { guideOpen: true },
  parameters: {
    docs: { description: { story: 'An in-app walkthrough of controls, relative movement, state bands, transition frequencies, coverage and limitations.' } }
  },
  play: async ({ canvasElement }) => {
    const c = within(canvasElement);
    await expect(c.getByRole('heading', { name: '1. Set the comparison' })).toBeVisible();
    await expect(c.getByText(/12 of 20 transitions/)).toBeVisible();
    await expect(c.getByText(/Missing data breaks the chain/)).toBeVisible();
  }
};

export const ToggleReadingGuide: Story = {
  tags: ['interaction'],
  play: async ({ canvasElement, step }) => {
    const c = within(canvasElement);
    const guide = c.getByText('How to use and read this');
    const content = c.getByRole('heading', { name: '1. Set the comparison', hidden: true });
    await step('Open the guide', async () => {
      await expect(content).not.toBeVisible();
      await userEvent.click(guide);
      await expect(content).toBeVisible();
    });
    await step('Close the guide when finished reading', async () => {
      await userEvent.click(guide);
      await expect(content).not.toBeVisible();
    });
  }
};

export const GuideWithoutHistory: Story = {
  tags: ['empty', 'edge-case'],
  args: { guideOpen: true, chain: emptyChain, matrix: missingMatrix },
  play: async ({ canvasElement }) => {
    const c = within(canvasElement);
    await expect(c.getByRole('heading', { name: '5. Check the evidence' })).toBeVisible();
    await expect(c.getByText('0.0% coverage')).toBeVisible();
  }
};

export const NarrowReadingGuide: Story = {
  tags: ['edge-case'],
  args: { guideOpen: true, width: 900, height: 1000 }
};
