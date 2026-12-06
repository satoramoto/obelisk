import type { RelativeRow } from '../widgets/RelativeMovement/RelativeMovement.model';

// Illustration only. The Desk supplies the saved market observations instead.
export const relativeRows: RelativeRow[] = [
  { symbol: 'ETH-USD', status: 'ready', relativeReturnPct: -2.19, assetReturnPct: -7.70, beta: 0.81, correlation: 0.85, coverage: 0.994,
    observedFrom: '2026-12-05T09:16:00Z', observedTo: '2026-12-05T15:15:00Z' },
  { symbol: 'SOL-USD', status: 'ready', relativeReturnPct: 1.65, assetReturnPct: -4.07, beta: 0.69, correlation: 0.89, coverage: 0.994,
    observedFrom: '2026-12-05T09:16:00Z', observedTo: '2026-12-05T15:15:00Z' },
  { symbol: 'PEARL-USD', status: 'stale', relativeReturnPct: 3.28, assetReturnPct: -1.93, beta: 0.01, correlation: 0.01, coverage: 0.680,
    observedFrom: '2026-12-05T09:16:00Z', observedTo: '2026-12-05T15:11:00Z' },
];
export const relativeMissing: RelativeRow[] = [
  { symbol: 'NEW-USD', status: 'insufficient_history', relativeReturnPct: null, assetReturnPct: null, beta: null, correlation: null, coverage: 0, observedFrom: null, observedTo: null },
  { symbol: 'QUIET-USD', status: 'constant_benchmark', relativeReturnPct: 0, assetReturnPct: 0, beta: null, correlation: null, coverage: 1, observedFrom: '2026-12-05T09:16:00Z', observedTo: '2026-12-05T15:15:00Z' },
];
