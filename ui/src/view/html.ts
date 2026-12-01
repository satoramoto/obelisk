import type { Node } from './index';

const VOID = new Set(['br', 'hr', 'img', 'input', 'meta', 'link']);

function escape(text: string): string {
  return text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
}

/** Writes a view tree as HTML, attributes in the order given: what a Rails helper must match. */
export function renderHtml(node: Node): string {
  if (node.kind === 'text') return escape(node.text);
  const attrs = Object.entries(node.attrs)
    .map(([name, value]) => (value === true ? ` ${name}` : ` ${name}="${escape(String(value))}"`))
    .join('');
  if (VOID.has(node.tag)) return `<${node.tag}${attrs}>`;
  return `<${node.tag}${attrs}>${node.children.map(renderHtml).join('')}</${node.tag}>`;
}
