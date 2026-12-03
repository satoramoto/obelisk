// Widget/Watchlist: markets with a sparkline, last and 24h change, filtered by list. Picking a
// row loads that market into the widget's link group.
import { h } from '../../view';
import { icon } from '../../icons';
import { panelView, toolbarView, columnsView, type PanelChrome } from '../../parts/Panel/Panel.model';
import { tabsView } from '../../parts/Tabs/Tabs.model';
import { watchlistRowView, type WatchlistRowProps } from '../../parts/WatchlistRow/WatchlistRow.model';
import type { LinkGroup } from '../../parts/PanelHeader/PanelHeader.model';

export interface WatchlistProps extends PanelChrome {
  rows: Omit<WatchlistRowProps, 'selected'>[];
  selected?: string;
  list?: string;
  lists?: string[];
  query?: string;
  link?: LinkGroup;
  width?: number;
  height?: number;
}

export function watchlistView({
  rows, selected, list = 'Favorites', lists = ['Favorites', 'Majors', 'DeFi', 'L2', 'All'], query = '', link = 'amber', width = 300, height = 520,
  expanded, menu,
}: WatchlistProps) {
  const needle = query.trim().toLowerCase();
  const shown = needle ? rows.filter((row) => `${row.symbol} ${row.name}`.toLowerCase().includes(needle)) : rows;
  return panelView(
    { title: 'Watchlist', link, width, height, expanded, menu },
    h('div', { class: 'ob-watchlist__search' },
      h('label', { class: 'ob-search' },
        icon('search', 14),
        h('input', { type: 'search', class: 'ob-search__input', placeholder: 'Search markets', value: query || undefined, 'aria-label': 'Search markets' }),
      ),
      h('button', { type: 'button', class: 'ob-icon-button ob-watchlist__add', title: 'Add markets', 'aria-label': 'Add markets' }, icon('plus', 14)),
    ),
    toolbarView(tabsView({ tabs: lists, active: list, label: 'List' })),
    columnsView([{ label: 'Market', width: 120 }, { label: '' }, { label: 'Last · 24h', width: 100, align: 'end' }]),
    shown.length
      ? h('ul', { class: 'ob-watchlist__rows', role: 'listbox', 'aria-label': 'Markets' }, shown.map((row) => watchlistRowView({ ...row, selected: row.symbol === selected })))
      : h('p', { class: 'ob-empty' }, `No markets match “${query}”.`),
  );
}
