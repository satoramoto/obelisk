// A small line of recent closes, toned by the change over its span (the Watchlist Row's 48 × 16).
import { h } from '../../view';

export interface SparklineProps {
  points: number[];
  width?: number;
  height?: number;
}

/** The points as an SVG path across width × height, inset by half a stroke. */
export function sparkPath(points: number[], width: number, height: number): string {
  if (points.length < 2) return '';
  const min = Math.min(...points);
  const max = Math.max(...points);
  const span = max - min || 1;
  const inset = 0.75;
  return points
    .map((value, index) => {
      const x = (index / (points.length - 1)) * width;
      const y = inset + (1 - (value - min) / span) * (height - inset * 2);
      return `${index === 0 ? 'M' : 'L'}${x.toFixed(1)} ${y.toFixed(1)}`;
    })
    .join(' ');
}

export function sparklineView({ points, width = 48, height = 16 }: SparklineProps) {
  const up = points.length < 2 || points[points.length - 1] >= points[0];
  return h(
    'svg',
    { class: 'ob-sparkline', 'data-direction': up ? 'up' : 'down', width, height, viewBox: `0 0 ${width} ${height}`, fill: 'none', 'aria-hidden': 'true' },
    h('path', { d: sparkPath(points, width, height), stroke: 'currentColor', 'stroke-width': 1.2, 'stroke-linejoin': 'round', 'stroke-linecap': 'round' }),
  );
}
