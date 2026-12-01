import type { Node } from './index';
import { Tree } from './react';

/** A React component drawing a part's view function, for stories: `export const Chip = part(chipView)`. */
export function part<P extends object>(view: (props: P) => Node, name?: string) {
  const Part = (props: P) => <Tree tree={view(props)} />;
  Part.displayName = name ?? view.name.replace(/View$/, '');
  return Part;
}
