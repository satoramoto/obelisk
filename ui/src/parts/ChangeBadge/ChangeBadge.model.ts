// A 24h (or period) change in a toned pill (Figma: Change Badge).
import { h } from '../../view';
import { direction, percent } from '../../format';

export interface ChangeBadgeProps {
  /** The change in percent: 2.41 is +2.41%. */
  change: number;
}

export function changeBadgeView({ change }: ChangeBadgeProps) {
  return h('span', { class: 'ob-change-badge ob-num', 'data-direction': direction(change) }, percent(change));
}
