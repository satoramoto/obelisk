import type { Meta, StoryObj } from '@storybook/react-vite';
import { EdgeLadder } from '../components';
import { edgeRoutes, edgeVenues } from '../fixtures/sample';
const meta: Meta<typeof EdgeLadder> = {
  title: 'Widgets/Edge Ladder',
  component: EdgeLadder,
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Edge Ladder. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const EdgeLadderPearl: StoryObj<typeof EdgeLadder> = {
  tags: ["happy-path"],
  name: 'Edge · PEARL',
  render: args => <EdgeLadder {...args} />,
  args: {
    symbol: 'PEARL',
    venues: edgeVenues,
    routes: edgeRoutes,
    size: 1000,
    width: 900,
    height: 400
  }
};
