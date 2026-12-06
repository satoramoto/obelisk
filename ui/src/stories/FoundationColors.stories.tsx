import type { Meta, StoryObj } from '@storybook/react-vite';
import tokens from '../tokens/tokens.json';
const groups = Object.entries(tokens.color).reduce<Record<string, string[]>>((acc, [key]) => {
  const group = key.split('/')[0];
  (acc[group] ??= []).push(key);
  return acc;
}, {});
const meta: Meta = {
  title: 'Foundations/Colors',
  tags: ['autodocs'],
  parameters: {
    docs: {
      description: {
        component: 'Obelisk Colors. Shared design tokens in dark and light. Controls describe the selected state; Rails owns navigation and data loading.'
      }
    }
  }
};
export default meta;
export const Colors: StoryObj = {
  tags: ["happy-path"],
  render: () => <div style={{
    display: 'grid',
    gap: 24
  }}>
      {Object.entries(groups).map(([group, keys]) => <section key={group}>
          <h3 style={{
        margin: '0 0 8px',
        fontSize: 12,
        color: 'var(--text-secondary)'
      }}>{group}</h3>
          <div style={{
        display: 'flex',
        flexWrap: 'wrap',
        gap: 12
      }}>
            {keys.map(key => <figure key={key} style={{
          margin: 0,
          width: 132
        }}>
                <div style={{
            height: 48,
            borderRadius: 6,
            border: '1px solid var(--border-default)',
            background: `var(--${key.replace('/', '-')})`
          }} />
                <figcaption className="ob-num" style={{
            fontSize: 10,
            marginTop: 4,
            color: 'var(--text-secondary)'
          }}>--{key.replace('/', '-')}</figcaption>
              </figure>)}
          </div>
        </section>)}
    </div>
};
