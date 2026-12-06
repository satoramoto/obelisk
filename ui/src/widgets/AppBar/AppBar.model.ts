// App Bar: the mark, saved layouts as tabs (+ adds one), the venues' connection, the read-only
// badge, the Edit layout toggle and the signed-in person.
import { h, type ElementNode } from '../../view';
import { icon, obeliskMark } from '../../icons';
import { tabsView } from '../../parts/Tabs/Tabs.model';
import { venues, type Venue } from '../../parts/VenueTag/VenueTag.model';

export interface AppBarProps {
  layouts: string[];
  layout: string;
  /** Venues whose feeds are up; Live shows when all are. */
  connected?: Venue[];
  editing?: boolean;
  initial?: string;
  width?: number;
  backfill?: ElementNode;
}

export function appBarView({ layouts, layout, connected = venues, editing = false, initial = 'S', width, backfill }: AppBarProps) {
  const live = connected.length === venues.length;
  return h(
    'header',
    { class: 'ob-app-bar', style: width ? `width: ${width}px` : undefined },
    h('span', { class: 'ob-app-bar__logo' }, obeliskMark(), h('span', { class: 'ob-app-bar__name' }, 'Obelisk')),
    h('nav', { class: 'ob-app-bar__layouts', 'aria-label': 'Layouts' },
      tabsView({ tabs: layouts, active: layout, label: 'Layouts' }),
      h('button', { type: 'button', class: 'ob-icon-button', 'aria-label': 'New layout' }, icon('plus')),
    ),
    h('span', { class: 'ob-spacer' }),
    h('span', { class: 'ob-app-bar__status', 'data-live': live ? 'true' : 'false' },
      h('span', { class: 'ob-app-bar__status-dot' }),
      h('span', { class: 'ob-app-bar__status-word' }, live ? 'Live' : connected.length ? 'Partial' : 'Offline'),
      h('span', { class: 'ob-num ob-secondary' }, venues.map((v) => `· ${connected.includes(v) ? v : v + '×'}`).join(' ')),
    ),
    h('span', { class: 'ob-app-bar__badge' }, 'Read-only'),
    backfill,
    h('button', { type: 'button', class: 'ob-button', 'aria-pressed': editing ? 'true' : 'false' }, icon('layout', 14), editing ? 'Done' : 'Edit layout'),
    h('span', { class: 'ob-app-bar__avatar', 'aria-label': 'Account' }, initial),
  );
}
