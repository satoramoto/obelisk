// The header on every widget (Figma: Panel Header). The link group dot is IBKR's: widgets that
// share a colour follow one selected market; None leaves the widget on its own. The drag handle
// moves the panel in Edit layout mode.
import { h } from '../../view';
import { icon } from '../../icons';

export type LinkGroup = 'none' | 'amber' | 'cyan' | 'violet' | 'lime';
export const linkGroups: LinkGroup[] = ['none', 'amber', 'cyan', 'violet', 'lime'];

export interface PanelHeaderProps {
  title: string;
  link?: LinkGroup;
  /** The market the widget shows, in its chip; leave out for a widget with no one market. */
  symbol?: string;
}

export function panelHeaderView({ title, link = 'none', symbol }: PanelHeaderProps) {
  return h(
    'header',
    { class: 'ob-panel-header' },
    h('span', { class: 'ob-panel-header__drag', title: 'Drag to move (Edit layout)' }, icon('drag')),
    h('span', {
      class: 'ob-link-dot',
      'data-link': link,
      role: 'img',
      'aria-label': link === 'none' ? 'Not linked' : `Link group ${link}`,
      title: link === 'none' ? 'Not linked' : `Link group: ${link}`,
    }),
    h('h2', { class: 'ob-panel-header__title' }, title),
    symbol !== undefined &&
      h('span', { class: 'ob-symbol-chip ob-num' }, symbol, icon('chevron', 12)),
    h('span', { class: 'ob-spacer' }),
    h('span', { class: 'ob-panel-header__action', title: 'Expand' }, icon('expand', 16, 'Expand')),
    h('span', { class: 'ob-panel-header__action', title: 'More' }, icon('more', 16, 'More')),
  );
}
