// The header on every widget (Figma: Panel Header). The link group dot is IBKR's: widgets that
// share a colour follow one selected market; None leaves the widget on its own. The drag handle
// moves the panel in Edit layout mode.
//
// Expand fills the Desk with the widget (Coinbase Advanced's maximize); expanded, it reads Restore.
// More, or the symbol chip, opens the widget's menu under the header: its market, its link group,
// and Expand. The Desk keeps both in the page's address (`expand=chart`, `menu=chart`).
import { h } from '../../view';
import { icon } from '../../icons';

export type LinkGroup = 'none' | 'amber' | 'cyan' | 'violet' | 'lime';
export const linkGroups: LinkGroup[] = ['none', 'amber', 'cyan', 'violet', 'lime'];

/** What the open menu offers beside Expand: markets to pick, and whether the link group can change. */
export interface PanelMenuProps {
  markets?: string[];
  linkable?: boolean;
}

export interface PanelHeaderProps {
  title: string;
  link?: LinkGroup;
  /** The market the widget shows, in its chip; leave out for a widget with no one market. */
  symbol?: string;
  /** The widget fills the Desk. */
  expanded?: boolean;
  /** The widget's menu, drawn open; leave out while it is closed. */
  menu?: PanelMenuProps;
  /** Expand and More; false for a panel that is not on the Desk's grid (the pair browser). */
  actions?: boolean;
}

function linkLabel(link: LinkGroup) {
  return link === 'none' ? 'Not linked' : `Link group: ${link}`;
}

export function panelHeaderView({ title, link = 'none', symbol, expanded = false, menu, actions = true }: PanelHeaderProps) {
  const open = menu !== undefined;
  return h(
    'header',
    { class: 'ob-panel-header' },
    h('span', { class: 'ob-panel-header__drag', title: 'Drag to move (Edit layout)' }, icon('drag')),
    h('span', {
      class: 'ob-link-dot',
      'data-link': link,
      role: 'img',
      'aria-label': link === 'none' ? 'Not linked' : `Link group ${link}`,
      title: linkLabel(link),
    }),
    h('h2', { class: 'ob-panel-header__title' }, title),
    symbol !== undefined &&
      h('button', { type: 'button', class: 'ob-symbol-chip ob-num', 'data-command': 'menu', 'aria-haspopup': 'menu', 'aria-expanded': String(open), title: 'Change market' },
        symbol, icon('chevron', 12)),
    h('span', { class: 'ob-spacer' }),
    actions && [
      h('button', { type: 'button', class: 'ob-panel-header__action', 'data-command': 'expand', 'aria-pressed': String(expanded), title: expanded ? 'Restore' : 'Expand' },
        icon(expanded ? 'collapse' : 'expand', 16, expanded ? 'Restore' : 'Expand')),
      h('button', { type: 'button', class: 'ob-panel-header__action', 'data-command': 'menu', 'aria-haspopup': 'menu', 'aria-expanded': String(open), title: 'More' },
        icon('more', 16, 'More')),
    ],
    actions && open && panelMenuView({ title, link, symbol, expanded, ...menu }),
  );
}

/** The menu More opens: the widget's market, its link group, and Expand or Restore. */
export function panelMenuView({ title, link = 'none', symbol, expanded = false, markets = [], linkable = false }: PanelHeaderProps & PanelMenuProps) {
  return h(
    'div',
    { class: 'ob-panel-menu', role: 'menu', 'aria-label': `${title} menu` },
    markets.length > 0 && [
      h('span', { class: 'ob-panel-menu__label' }, 'Market'),
      h('div', { class: 'ob-panel-menu__markets' },
        markets.map((market) =>
          h('button', { type: 'button', class: 'ob-panel-menu__market ob-num', role: 'menuitemradio', 'aria-checked': String(market === symbol), 'data-symbol': market }, market),
        ),
      ),
    ],
    linkable && [
      h('span', { class: 'ob-panel-menu__label' }, 'Link group'),
      h('div', { class: 'ob-panel-menu__links' },
        linkGroups.map((group) =>
          h('button', { type: 'button', class: 'ob-panel-menu__link', role: 'menuitemradio', 'aria-checked': String(group === link), 'data-link': group, title: linkLabel(group), 'aria-label': linkLabel(group) }),
        ),
      ),
    ],
    h('button', { type: 'button', class: 'ob-panel-menu__item', role: 'menuitem', 'data-command': 'expand' },
      icon(expanded ? 'collapse' : 'expand', 14), expanded ? 'Restore' : 'Expand'),
  );
}
