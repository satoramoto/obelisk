import type { ChainSummary, MarkovProps, RelativeSlot } from '../widgets/Markov/Markov.model';
import { states } from '../parts/StateTag/StateTag.model';

// Deterministic illustration, not exchange data. Counts, probabilities, coverage and the visible
// strip are calculated from the same seven-day sequence of 5-minute returns, including its gaps.
const slots: RelativeSlot[] = Array.from({ length: 2016 }, (_, i) => {
  const index = i === 2015 ? 0 : Math.floor(i / 6) % 3;
  const missing = i !== 2015 && i % 19 === 0;
  return {
    at: new Date(Date.UTC(2026, 10, 29, 12, 5) + i * 300000).toISOString().replace('.000Z', 'Z'),
    returnBps: missing ? null : [-16, 0, 20][index],
    state: missing ? null : states[index],
  };
});
function summarize(sequence: RelativeSlot[]): ChainSummary {
  const counts = states.map(() => states.map(() => 0));
  sequence.slice(1).forEach((slot, i) => {
    if (slot.state && sequence[i].state) counts[states.indexOf(sequence[i].state!)][states.indexOf(slot.state)]++;
  });
  const observed = sequence.filter(slot => slot.state !== null);
  const latest = observed.at(-1);
  return {
    samples: observed.length,
    expectedSamples: sequence.length,
    coverage: observed.length / sequence.length,
    transitions: counts.flat().reduce((a, b) => a + b, 0),
    latestReturnBps: latest?.returnBps ?? null,
    latestState: latest?.state ?? null,
    latestAt: latest?.at ?? null,
    stale: latest?.at !== sequence.at(-1)?.at,
    rows: states.map((state, i) => {
      const count = counts[i].reduce((a, b) => a + b, 0);
      return { state, count, cells: states.map((next, j) => ({
        state: next, count: counts[i][j], probability: count ? counts[i][j] / count : null,
      })) };
    }),
    timeline: sequence.slice(-120),
  };
}
export const sampleChain = summarize(slots);
export const transitionRows = sampleChain.rows;
export const emptyChain = summarize(slots.map(slot => ({ ...slot, state: null, returnBps: null })));
export const emptyTransitionRows = emptyChain.rows;
export const staleChain = summarize(slots.map((slot, i) => i < 1992 ? slot : { ...slot, state: null, returnBps: null }));
export const sparseChain = summarize(slots.map((slot, i) => ({
  ...slot, state: i >= 2014 ? 'tracking' : null, returnBps: i >= 2014 ? 0 : null,
})));

const symbols = ['BTC-USD', 'ETH-USD', 'SOL-USD', 'PEARL-USD'];
export const relativeMatrix = (last: (number | null)[]) => symbols.map((symbol, i) => ({
  symbol,
  cells: symbols.map((benchmark, j) => ({
    benchmark, returnBps: last[i] === null || last[j] === null ? null : last[i]! - last[j]!,
  })),
}));
export const missingMatrix = relativeMatrix([null, null, null, null]);
export const markovSample: MarkovProps = {
  venue: 'CB', quote: 'USD', interval: '5m', window: '7D', band: '10bp',
  from: '2026-11-29T12:00:00Z', to: '2026-12-06T12:00:00Z',
  symbols, matrix: relativeMatrix([4, -12, 20, null]),
  asset: 'ETH-USD', benchmark: 'BTC-USD', chain: sampleChain,
};
