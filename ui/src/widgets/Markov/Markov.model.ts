import { h } from '../../view';
import { markovGuideView } from './Markov.guide';
import { panelView, toolbarView, type PanelChrome } from '../../parts/Panel/Panel.model';
import { tabsView } from '../../parts/Tabs/Tabs.model';
import { venueTagView, type Venue } from '../../parts/VenueTag/VenueTag.model';
import { relativeMatrixView, type RelativeMatrixProps } from '../../parts/RelativeMatrix/RelativeMatrix.model';
import { transitionMatrixView, probability, type TransitionRow } from '../../parts/TransitionMatrix/TransitionMatrix.model';
import { stateTagView, type RelativeState } from '../../parts/StateTag/StateTag.model';
export interface RelativeSlot {
  at: string;
  returnBps: number | null;
  state: RelativeState | null;
}
export interface ChainSummary {
  samples: number;
  expectedSamples: number;
  coverage: number;
  transitions: number;
  latestReturnBps: number | null;
  latestState: RelativeState | null;
  latestAt: string | null;
  stale: boolean;
  rows: TransitionRow[];
  timeline: RelativeSlot[];
}
export interface MarkovProps extends RelativeMatrixProps, PanelChrome {
  chain: ChainSummary | null;
  guideOpen?: boolean;
  venue?: Venue;
  quote?: string;
  interval?: string;
  window?: string;
  band?: string;
  from: string;
  to: string;
  width?: number;
  height?: number;
}
const control = (label: string, tabs: string[], active: string) => h('div', {
  class: 'ob-markov__control'
}, h('span', {}, label), tabsView({
  tabs,
  active,
  label
}));
function timeline(chain: ChainSummary) {
  return h('div', {
    class: 'ob-markov__history'
  }, h('h3', {}, 'Recent states'), h('div', {
    class: 'ob-markov__timeline',
    role: 'img',
    'aria-label': `${chain.timeline.length} candle slots; underperforming, tracking, outperforming or missing`
  }, chain.timeline.map(point => h('span', {
    'data-state': point.state ?? 'missing',
    title: `${point.at} · ${point.state ?? 'Missing'}${point.returnBps === null ? '' : ` · ${point.returnBps.toFixed(1)} log bp`}`
  }))), h('div', {
    class: 'ob-markov__time-labels ob-num'
  }, h('span', {}, chain.timeline[0]?.at ?? '—'), h('span', {}, chain.timeline.at(-1)?.at ?? '—')), h('div', {
    class: 'ob-markov__legend'
  }, ['underperforming', 'tracking', 'outperforming', null].map(state => stateTagView({
    state: state as RelativeState | null
  }))));
}
function detail(props: MarkovProps) {
  const {
    chain,
    asset,
    benchmark
  } = props;
  if (!chain || asset === benchmark) return h('div', {
    class: 'ob-markov__empty',
    role: asset === benchmark && asset ? 'alert' : 'status'
  }, asset === benchmark && asset ? 'Choose two different markets to inspect their chain.' : 'Watch at least two markets on this venue with the same quote currency.');
  const current = chain.rows.find(row => row.state === chain.latestState);
  return h('section', {
    class: 'ob-markov__detail',
    'aria-label': 'Selected pair chain'
  }, h('div', {
    class: 'ob-markov__heading'
  }, h('h2', {}, `${asset} / ${benchmark}`), stateTagView({
    state: chain.latestState
  })), h('p', {
    class: 'ob-markov__note'
  }, `${chain.stale ? 'Stale · ' : ''}Last observed close: ${chain.latestAt ?? 'none'}`), h('div', {
    class: 'ob-markov__stats'
  }, h('span', {}, `${chain.samples} / ${chain.expectedSamples} returns`), h('span', {}, `${(chain.coverage * 100).toFixed(1)}% coverage`), h('span', {}, `${chain.transitions} adjacent transitions`)), h('h3', {}, 'Historical next state'), h('p', {
    class: 'ob-markov__note'
  }, current ? `After ${current.state} · ${current.count} observed transitions` : 'No observed state yet'), h('div', {
    class: 'ob-markov__next'
  }, (current?.cells ?? []).map(cell => h('div', {}, h('span', {
    'aria-hidden': 'true'
  }, '→'), stateTagView({
    state: cell.state
  }), h('strong', {
    class: 'ob-num'
  }, probability(cell.probability))))), transitionMatrixView({
    rows: chain.rows,
    current: chain.latestState
  }), timeline(chain), h('p', {
    class: 'ob-markov__note'
  }, 'Observed frequencies, not a validated forecast. Empty rows have no estimate; small counts can change sharply.'));
}
export function markovView(props: MarkovProps) {
  const {
    venue = 'CB',
    quote = 'USD',
    interval = '5m',
    window = '7D',
    band = '10bp',
    width = 1500,
    height = 850,
    expanded,
    menu
  } = props;
  return panelView({
    title: 'Relative Markov chains',
    width,
    height,
    expanded,
    menu
  }, toolbarView(control('Interval', ['1m', '5m', '15m', '1H', '4H', '1D'], interval), control('Window', ['24H', '7D', '30D'], window), control('Band', ['0bp', '5bp', '10bp', '25bp', '50bp'], band)), toolbarView(control('Venue', ['CB', 'KR', 'CDC', 'GT'], venue), control('Quote', ['USD', 'USDT', 'USDC', 'EUR', 'BTC', 'ETH'], quote), h('span', {
    class: 'ob-spacer'
  }), venueTagView({
    venue
  }), h('span', {
    class: 'ob-markov__note'
  }, quote)), h('div', {
    class: 'ob-markov__body'
  }, markovGuideView(props.guideOpen), h('section', {
    class: 'ob-markov__overview',
    'aria-label': 'All pair comparisons'
  }, h('h2', {}, 'Every pair, one clock'), h('p', {
    class: 'ob-markov__note'
  }, `Latest closed ${interval} candle · ${props.to}`), relativeMatrixView(props), h('p', {
    class: 'ob-markov__note'
  }, 'Row versus column · log-return bp · select a cell to inspect its chain'), h('div', {
    class: 'ob-markov__definition'
  }, h('h3', {}, `Tracking band: ±${band}`), h('p', {}, 'Below the band: underperforming. Inside: tracking. Above: outperforming.'), h('p', {}, 'Each return compares the same two closed candle boundaries. Missing endpoints stay missing.'), h('p', {
    class: 'ob-num'
  }, `${props.from} → ${props.to}`))), detail(props)), h('footer', {
    class: 'ob-markov__footer'
  }, 'Calculated by Obelisk · same venue and quote · UTC boundaries · refreshes within 30 seconds'));
}
