// The view tree every part draws: plain objects, no framework. A part's model returns a tree;
// React draws it in Storybook (./react.tsx) and renderHtml writes it as the HTML Rails will
// write (./html.ts), so the goldens hold the two to the same markup.

export type Attrs = Record<string, string | number | boolean | undefined | null>;

export interface ElementNode {
  kind: 'element';
  tag: string;
  attrs: Attrs;
  children: Node[];
}

export interface TextNode {
  kind: 'text';
  text: string;
}

export type Node = ElementNode | TextNode;
export type Child = Node | string | number | false | null | undefined | Child[];

function flatten(children: Child[], out: Node[] = []): Node[] {
  for (const child of children) {
    if (child === false || child === null || child === undefined) continue;
    if (Array.isArray(child)) flatten(child, out);
    else if (typeof child === 'string' || typeof child === 'number') out.push({ kind: 'text', text: String(child) });
    else out.push(child);
  }
  return out;
}

/** An element: `h('span', { class: 'ob-tag' }, 'CB')`. Undefined, null and false attributes are dropped. */
export function h(tag: string, attrs: Attrs = {}, ...children: Child[]): ElementNode {
  const kept: Attrs = {};
  for (const [name, value] of Object.entries(attrs)) {
    if (value !== undefined && value !== null && value !== false) kept[name] = value;
  }
  return { kind: 'element', tag, attrs: kept, children: flatten(children) };
}

/** Joins class names, skipping the empty ones. */
export function cx(...names: (string | false | null | undefined)[]): string {
  return names.filter(Boolean).join(' ');
}

/** Inline custom properties, for a value only the data knows (a depth bar's width). */
export function vars(values: Record<string, string | number>): string {
  return Object.entries(values).map(([name, value]) => `--${name}: ${value}`).join('; ');
}
