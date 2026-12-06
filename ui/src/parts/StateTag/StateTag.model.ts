import { h } from '../../view';
export type RelativeState = 'underperforming' | 'tracking' | 'outperforming';
export const states: RelativeState[] = ['underperforming', 'tracking', 'outperforming'];
export const stateNames = {
  underperforming: 'Underperforming',
  tracking: 'Tracking',
  outperforming: 'Outperforming'
};
export function stateTagView({
  state
}: {
  state: RelativeState | null;
}) {
  return h('span', {
    class: 'ob-state-tag',
    'data-state': state ?? 'missing'
  }, state ? stateNames[state] : 'Missing');
}
