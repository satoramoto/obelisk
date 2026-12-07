import { createElement, type ReactNode } from 'react';
import type { Node } from './index';

// Attribute names React spells differently: class, for, and SVG's hyphenated presentation
// attributes (stroke-width → strokeWidth). data-* and aria-* stay as written.
const RENAMED: Record<string, string> = { maxlength: 'maxLength', class: 'className', for: 'htmlFor', tabindex: 'tabIndex', viewbox: 'viewBox' };

function reactName(name: string): string {
  if (RENAMED[name]) return RENAMED[name];
  if (name.startsWith('data-') || name.startsWith('aria-')) return name;
  return name.replace(/-([a-z])/g, (_, c: string) => c.toUpperCase());
}

function styleObject(css: string): Record<string, string> {
  const style: Record<string, string> = {};
  for (const declaration of css.split(';')) {
    const at = declaration.indexOf(':');
    if (at < 0) continue;
    const name = declaration.slice(0, at).trim();
    const value = declaration.slice(at + 1).trim();
    if (name) style[name.startsWith('--') ? name : name.replace(/-([a-z])/g, (_, c: string) => c.toUpperCase())] = value;
  }
  return style;
}

function draw(node: Node, key?: number): ReactNode {
  if (node.kind === 'text') return node.text;
  const props: Record<string, unknown> = { key };
  for (const [name, value] of Object.entries(node.attrs)) {
    if (name === 'style') props.style = styleObject(String(value));
    else if (name === 'value' && (node.tag === 'input' || node.tag === 'textarea')) props.defaultValue = value; // the HTML's value is where the field starts
    else props[reactName(name)] = value;
  }
  return createElement(node.tag, props, ...node.children.map((child, index) => draw(child, index)));
}

/** Draws a part's view tree with React, for stories. */
export function Tree({ tree }: { tree: Node }) {
  return <>{draw(tree)}</>;
}
