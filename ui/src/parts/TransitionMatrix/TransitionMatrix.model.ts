import { h } from '../../view';
import { states, stateTagView, type RelativeState } from '../StateTag/StateTag.model';
export interface TransitionCell {
  state: RelativeState;
  count: number;
  probability: number | null;
}
export interface TransitionRow {
  state: RelativeState;
  count: number;
  cells: TransitionCell[];
}
export interface TransitionMatrixProps {
  rows: TransitionRow[];
  current?: RelativeState | null;
}
export const probability = (value: number | null) => value === null ? '—' : `${(value * 100).toFixed(1)}%`;
export function transitionMatrixView({
  rows,
  current
}: TransitionMatrixProps) {
  return h('table', {
    class: 'ob-transition-matrix',
    'aria-label': 'Markov transition probabilities'
  }, h('thead', {}, h('tr', {}, h('th', {
    scope: 'col'
  }, 'From ↓ / Next →'), states.map(state => h('th', {
    scope: 'col'
  }, stateTagView({
    state
  }))))), h('tbody', {}, rows.map(row => h('tr', {
    'data-current': String(row.state === current)
  }, h('th', {
    scope: 'row'
  }, stateTagView({
    state: row.state
  }), h('small', {}, `${row.count} transitions`)), row.cells.map(cell => h('td', {
    style: `--probability: ${Math.round((cell.probability ?? 0) * 35)}%`
  }, h('strong', {
    class: 'ob-num'
  }, probability(cell.probability)), h('small', {}, `${cell.count} observed`)))))));
}
