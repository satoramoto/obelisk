import type { Meta, StoryObj } from '@storybook/react-vite';
const meta: Meta = {
  title: 'Foundations/Type',
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Type. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const Type: StoryObj = {
  tags: ["happy-path"],
  render: () => <div style={{
    display: 'grid',
    gap: 10
  }}>
      <span style={{
      fontSize: 15,
      fontWeight: 600
    }}>Obelisk · 15 Semibold (logo)</span>
      <span style={{
      fontSize: 12,
      fontWeight: 500
    }}>Order Book · 12 Medium (panel title)</span>
      <span style={{
      fontSize: 11,
      fontWeight: 500,
      color: 'var(--text-secondary)'
    }}>Aggregated · 11 Medium (tab)</span>
      <span style={{
      fontSize: 10,
      color: 'var(--text-muted)'
    }}>Price USD · 10 Regular (column)</span>
      <span className="ob-num" style={{
      fontSize: 15,
      fontWeight: 500
    }}>97,412.50 · Mono 15 Medium (spread)</span>
      <span className="ob-num" style={{
      fontSize: 11
    }}>0.4821 · Mono 11 (rows)</span>
    </div>
};
