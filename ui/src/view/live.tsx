import { useEffect, useRef } from 'react';
import type { Node } from './index';
import { Tree } from './react';
import { mountPriceChart } from '../live/price_chart.js';

/**
 * Like part(), for a view whose markup carries live charts (data-controller="price-chart"): after
 * React draws the tree, each chart is mounted as Rails's Stimulus controller mounts it, and taken
 * down when the props change. Not on the virtual DOM the tests draw on, which has no canvas.
 */
export function live<P extends object>(view: (props: P) => Node, name: string) {
  const Live = (props: P) => {
    const host = useRef<HTMLDivElement>(null);
    useEffect(() => {
      if (import.meta.env.MODE === 'test' || !host.current) return;
      const charts = [...host.current.querySelectorAll<HTMLElement>('[data-controller~="price-chart"]')].map(mountPriceChart);
      return () => charts.forEach((chart) => chart.remove());
    }, [props]);
    return <div ref={host} style={{ display: 'contents' }}><Tree tree={view(props)} /></div>;
  };
  Live.displayName = name;
  return Live;
}
