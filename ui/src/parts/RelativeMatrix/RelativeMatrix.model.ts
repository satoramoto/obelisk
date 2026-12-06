import { h } from '../../view';
export interface RelativeCell {
  benchmark: string;
  returnBps: number | null;
}
export interface RelativeMatrixRow {
  symbol: string;
  cells: RelativeCell[];
}
export interface RelativeMatrixProps {
  symbols: string[];
  matrix: RelativeMatrixRow[];
  asset: string | null;
  benchmark: string | null;
}
export const bps = (value: number | null) => value === null ? '—' : `${value > 0 ? '+' : ''}${value.toFixed(1).replace('-', '−')}`;
export function relativeMatrixView({
  symbols,
  matrix,
  asset,
  benchmark
}: RelativeMatrixProps) {
  return h('div', {
    class: 'ob-relative-matrix__scroll'
  }, h('table', {
    class: 'ob-relative-matrix ob-num',
    'aria-label': 'Latest relative returns in log basis points'
  }, h('thead', {}, h('tr', {}, h('th', {
    scope: 'col'
  }, 'Row / column'), symbols.map(s => h('th', {
    scope: 'col'
  }, s)))), h('tbody', {}, matrix.map(row => h('tr', {}, h('th', {
    scope: 'row'
  }, row.symbol), row.cells.map(cell => h('td', {}, h('button', {
    type: 'button',
    class: 'ob-relative-matrix__cell',
    disabled: row.symbol === cell.benchmark,
    'data-tone': cell.returnBps === null || cell.returnBps === 0 ? 'flat' : cell.returnBps < 0 ? 'down' : 'up',
    'data-markov-asset': row.symbol,
    'data-markov-benchmark': cell.benchmark,
    'aria-pressed': String(asset === row.symbol && benchmark === cell.benchmark),
    'aria-label': `${row.symbol} versus ${cell.benchmark}: ${cell.returnBps === null ? 'missing' : `${bps(cell.returnBps)} log bp`}`
  }, row.symbol === cell.benchmark ? '·' : bps(cell.returnBps)))))))));
}
