// Obelisk's design tokens as CSS custom properties, written from tokens.json (the Figma
// variables). Dark is the default; [data-theme="light"] on any ancestor switches a subtree.
// The goldens test writes tokens.css from this, and fails when the two drift.
import tokens from './tokens.json';

const name = (key: string) => '--' + key.replace('/', '-');

export function tokensCss(): string {
  const color = Object.entries(tokens.color);
  const dims = Object.entries(tokens.dimension).map(([key, px]) => `  ${name(key)}: ${px}px;`);
  const fonts = Object.entries(tokens.font).map(([key, stack]) => `  --font-${key}: ${stack};`);
  const mode = (m: 'dark' | 'light') => color.map(([key, v]) => `  ${name(key)}: ${v[m]};`).join('\n');
  return [
    '/* Written by src/tokens/tokens.ts from tokens.json (the Figma variables). Do not edit; run npm run goldens. */',
    ':root, [data-theme="dark"] {',
    '  color-scheme: dark;',
    mode('dark'),
    '}',
    '[data-theme="light"] {',
    '  color-scheme: light;',
    mode('light'),
    '}',
    ':root {',
    ...dims,
    ...fonts,
    '}',
    '',
  ].join('\n');
}
