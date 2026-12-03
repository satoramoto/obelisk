// Widget/Positions & Balances: the reserved slot for account data. v1 draws a skeleton under a
// read-only notice; v2 binds it to authenticated venue accounts.
import { h } from '../../view';
import { icon } from '../../icons';
import { panelView, toolbarView, columnsView, type PanelChrome } from '../../parts/Panel/Panel.model';
import { tabsView } from '../../parts/Tabs/Tabs.model';

export interface PositionsBalancesProps extends PanelChrome {
  tab?: string;
  width?: number;
  height?: number;
}

const COLUMNS = [
  { label: 'Market', width: 90 }, { label: 'Side', width: 50 }, { label: 'Size', width: 80 },
  { label: 'Entry', width: 90 }, { label: 'Mark', width: 90 }, { label: '' }, { label: 'uPnL', width: 80, align: 'end' as const },
];
const SKELETON = [70, 30, 60, 70, 70, 60];

export function v2BadgeView() {
  return h('span', { class: 'ob-v2-badge', title: 'Arrives in v2' }, icon('lock', 12), 'v2');
}

export function positionsBalancesView({ tab = 'Positions', width = 560, height = 240, expanded, menu }: PositionsBalancesProps) {
  return panelView(
    { title: 'Positions & Balances', link: 'none', width, height, expanded, menu },
    toolbarView(
      tabsView({ tabs: ['Positions', 'Open Orders', 'Fills', 'Balances'], active: tab, label: 'Account' }),
      h('span', { class: 'ob-spacer' }),
      v2BadgeView(),
    ),
    columnsView(COLUMNS),
    h('div', { class: 'ob-locked' },
      h('div', { class: 'ob-skeleton', 'aria-hidden': 'true' },
        [0, 1, 2, 3].map(() => h('div', { class: 'ob-skeleton__row' }, SKELETON.map((w) => h('span', { class: 'ob-skeleton__bar', style: `width: ${w}px` })))),
      ),
      h('div', { class: 'ob-locked__message', role: 'note' },
        icon('lock', 18),
        h('p', { class: 'ob-locked__title' }, 'Read-only mode'),
        h('p', { class: 'ob-locked__body' }, 'Connect exchange API keys in v2 to see positions, orders and balances.'),
      ),
    ),
  );
}
