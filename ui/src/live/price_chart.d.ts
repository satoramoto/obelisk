// Types for price_chart.js, which stays plain JavaScript so Rails's importmap serves it as written.
export interface LivePriceChart {
  /** Reads the plot's data attributes again and draws what changed. */
  update(): void;
  remove(): void;
}
export function mountPriceChart(plot: HTMLElement): LivePriceChart;
