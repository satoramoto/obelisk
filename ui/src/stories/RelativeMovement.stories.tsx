import type { Meta, StoryObj } from '@storybook/react-vite';
import { RelativeMovement } from '../components';
import { relativeRows, relativeMissing } from '../fixtures/relative';
const meta: Meta<typeof RelativeMovement> = {
  title: 'Widgets/Relative Movement',
  component: RelativeMovement,
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Relative Movement. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const RelativeToBtc: StoryObj<typeof RelativeMovement> = {
  tags: ["happy-path"],
  name: 'Relative to BTC',
  render: args => <RelativeMovement {...args} />,
  args: {
    rows: relativeRows,
    period: '6H'
  }
};
export const RelativeInsufficient: StoryObj<typeof RelativeMovement> = {
  tags: ["edge-case"],
  name: 'Relative to BTC · incomplete history',
  render: args => <RelativeMovement {...args} />,
  args: {
    rows: relativeMissing
  }
};
export const RelativeEmpty: StoryObj<typeof RelativeMovement> = {
  tags: ["empty"],
  name: 'Relative to BTC · no watched pairs',
  render: args => <RelativeMovement {...args} />,
  args: {
    rows: []
  }
};
