// Widget/Recent Trades: the tape, newest first, every venue merged unless one is picked. A print
// at or over the large-trade threshold (in quote currency) is filled in its side's colour.
import { h } from '../../view';
import { panelView, toolbarView, columnsView, type PanelChrome } from '../../parts/Panel/Panel.model';
import { tabsView } from '../../parts/Tabs/Tabs.model';
import { tradeRowView, type TradeRowProps } from '../../parts/TradeRow/TradeRow.model';
import type { LinkGroup } from '../../parts/PanelHeader/PanelHeader.model';

export interface RecentTradesProps extends PanelChrome {
  symbol: string;
  base: string;
  quote: string;
  trades: Omit<TradeRowProps, 'large'>[];
  /** Quote notional at which a print counts as large; 50,000 draws "≥ $50k". */
  largeAt?: number;
  empty?: string;
  /** Show only large prints. */
  largeOnly?: boolean;
  source?: string;
  link?: LinkGroup;
  width?: number;
  height?: number;
}

export function largeLabel(amount: number): string {
  return amount >= 1000 ? `≥ $${amount / 1000}k` : `≥ $${amount}`;
}

export function recentTradesView({
  symbol, base, quote, trades, largeAt = 50_000, largeOnly = false, source = 'Aggregated', link = 'amber', width = 320, height = 440,
  expanded, menu, empty,
}: RecentTradesProps) {
  const rows = trades.map((trade) => ({ ...trade, large: trade.price * trade.size >= largeAt }));
  const shown = largeOnly ? rows.filter((row) => row.large) : rows;
  return panelView(
    { title: 'Trades', symbol, link, width, height, expanded, menu },
    toolbarView(
      tabsView({ tabs: ['All', largeLabel(largeAt)], active: largeOnly ? largeLabel(largeAt) : 'All', label: 'Filter' }),
      h('span', { class: 'ob-spacer' }),
      h('span', { class: 'ob-toolbar__note' }, source),
    ),
    columnsView([{ label: `Price ${quote}`, width: 100 }, { label: `Size ${base}`, width: 80, align: 'end' }, { label: '' }, { label: 'Venue', width: 30 }, { label: 'Time', width: 70, align: 'end' }]),
    !shown.length && empty ? h('p', { class: 'ob-empty' }, empty) : h('div', { class: 'ob-recent-trades__rows', role: 'rowgroup' }, shown.map(tradeRowView)),
  );
}
