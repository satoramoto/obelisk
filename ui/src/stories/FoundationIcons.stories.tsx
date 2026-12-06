import type { Meta, StoryObj } from '@storybook/react-vite';
import { iconNames, icon } from '../icons';
import { Tree } from '../view/react';
const meta: Meta = {
  title: 'Foundations/Icons',
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Icons. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const Icons: StoryObj = {
  tags: ["happy-path"],
  render: () => <div style={{
    display: 'flex',
    gap: 24,
    color: 'var(--text-secondary)'
  }}>
      {iconNames.map(name => <figure key={name} style={{
      margin: 0,
      display: 'grid',
      justifyItems: 'center',
      gap: 6
    }}>
          <Tree tree={icon(name)} />
          <figcaption style={{
        fontSize: 10
      }}>{name}</figcaption>
        </figure>)}
    </div>
};
