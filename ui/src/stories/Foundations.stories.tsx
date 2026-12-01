import type { Meta, StoryObj } from '@storybook/react-vite';
import tokens from '../tokens/tokens.json';
import { iconNames, icon } from '../icons';
import { Tree } from '../view/react';

const meta: Meta = { title: 'Foundations', parameters: { layout: 'padded' } };
export default meta;

const groups = Object.entries(tokens.color).reduce<Record<string, string[]>>((acc, [key]) => {
  const group = key.split('/')[0];
  (acc[group] ??= []).push(key);
  return acc;
}, {});

/** The Figma file's Color collection. Switch Theme in the toolbar for its Light mode. */
export const Colors: StoryObj = {
  render: () => (
    <div style={{ display: 'grid', gap: 24 }}>
      {Object.entries(groups).map(([group, keys]) => (
        <section key={group}>
          <h3 style={{ margin: '0 0 8px', fontSize: 12, color: 'var(--text-secondary)' }}>{group}</h3>
          <div style={{ display: 'flex', flexWrap: 'wrap', gap: 12 }}>
            {keys.map((key) => (
              <figure key={key} style={{ margin: 0, width: 132 }}>
                <div style={{ height: 48, borderRadius: 6, border: '1px solid var(--border-default)', background: `var(--${key.replace('/', '-')})` }} />
                <figcaption className="ob-num" style={{ fontSize: 10, marginTop: 4, color: 'var(--text-secondary)' }}>--{key.replace('/', '-')}</figcaption>
              </figure>
            ))}
          </div>
        </section>
      ))}
    </div>
  ),
};

/** Geist for words, Geist Mono for every number. */
export const Type: StoryObj = {
  render: () => (
    <div style={{ display: 'grid', gap: 10 }}>
      <span style={{ fontSize: 15, fontWeight: 600 }}>Obelisk · 15 Semibold (logo)</span>
      <span style={{ fontSize: 12, fontWeight: 500 }}>Order Book · 12 Medium (panel title)</span>
      <span style={{ fontSize: 11, fontWeight: 500, color: 'var(--text-secondary)' }}>Aggregated · 11 Medium (tab)</span>
      <span style={{ fontSize: 10, color: 'var(--text-muted)' }}>Price USD · 10 Regular (column)</span>
      <span className="ob-num" style={{ fontSize: 15, fontWeight: 500 }}>97,412.50 · Mono 15 Medium (spread)</span>
      <span className="ob-num" style={{ fontSize: 11 }}>0.4821 · Mono 11 (rows)</span>
    </div>
  ),
};

export const Spacing: StoryObj = {
  render: () => (
    <div style={{ display: 'grid', gap: 8 }}>
      {Object.entries(tokens.dimension).map(([key, px]) => (
        <div key={key} style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
          <span className="ob-num" style={{ width: 120, fontSize: 11, color: 'var(--text-secondary)' }}>--{key.replace('/', '-')}</span>
          <span style={{ width: px * 4, height: 8, background: 'var(--accent-default)', borderRadius: key.startsWith('radius') ? px : 0 }} />
          <span className="ob-num" style={{ fontSize: 11 }}>{px}px</span>
        </div>
      ))}
    </div>
  ),
};

/** The file's Icon/* set, drawn in the colour around them. */
export const Icons: StoryObj = {
  render: () => (
    <div style={{ display: 'flex', gap: 24, color: 'var(--text-secondary)' }}>
      {iconNames.map((name) => (
        <figure key={name} style={{ margin: 0, display: 'grid', justifyItems: 'center', gap: 6 }}>
          <Tree tree={icon(name)} />
          <figcaption style={{ fontSize: 10 }}>{name}</figcaption>
        </figure>
      ))}
    </div>
  ),
};
