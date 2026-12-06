import type { Meta, StoryObj } from '@storybook/react-vite';
import tokens from '../tokens/tokens.json';
const meta: Meta = {
  title: 'Foundations/Spacing',
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Spacing. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const Spacing: StoryObj = {
  tags: ["happy-path"],
  render: () => <div style={{
    display: 'grid',
    gap: 8
  }}>
      {Object.entries(tokens.dimension).map(([key, px]) => <div key={key} style={{
      display: 'flex',
      alignItems: 'center',
      gap: 12
    }}>
          <span className="ob-num" style={{
        width: 120,
        fontSize: 11,
        color: 'var(--text-secondary)'
      }}>--{key.replace('/', '-')}</span>
          <span style={{
        width: px * 4,
        height: 8,
        background: 'var(--accent-default)',
        borderRadius: key.startsWith('radius') ? px : 0
      }} />
          <span className="ob-num" style={{
        fontSize: 11
      }}>{px}px</span>
        </div>)}
    </div>
};
