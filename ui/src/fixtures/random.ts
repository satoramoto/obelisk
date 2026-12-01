// A seeded random source, so sample series are the same on every run (and in the goldens).
export function seeded(seed: number): () => number {
  let state = seed >>> 0;
  return () => {
    state = (state + 0x6d2b79f5) >>> 0;
    let t = state;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

/** A walk of `steps` + 1 points from `start` that ends exactly at `end`, wobbling by `noise`. */
export function bridge(start: number, end: number, steps: number, noise: number, seed: number): number[] {
  const random = seeded(seed);
  const walk = [0];
  for (let i = 1; i <= steps; i++) walk.push(walk[i - 1] + (random() - 0.5) * 2 * noise);
  const drift = walk[steps];
  return walk.map((w, i) => start + ((end - start) * i) / steps + w - (drift * i) / steps);
}
