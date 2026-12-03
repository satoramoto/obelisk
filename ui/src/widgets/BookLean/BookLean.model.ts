// Widget/Lean: which way each exchange's book for the coin leans, and which exchange moves first.
// Imbalance is (bid − ask) / (bid + ask) dollars resting within the band, from −1 to 1; the bar grows
// right, in the up colour, for a book heavy with bids. The microprice is the mid weighted toward the
// thinner side, in basis points from the mid. Who moves first is the lag that best lines up two
// exchanges' one-second moves over the last 15 minutes.
import { h } from '../../view';
import { bps } from '../../format';
import { panelView, toolbarView, columnsView, type PanelChrome } from '../../parts/Panel/Panel.model';
import { tabsView } from '../../parts/Tabs/Tabs.model';
import { venueTagView, type Venue } from '../../parts/VenueTag/VenueTag.model';
import type { LinkGroup } from '../../parts/PanelHeader/PanelHeader.model';

export interface LeanRow {
  venue: Venue;
  /** −1 to 1; null when the band holds nothing. */
  imbalance: number | null;
  micropriceBps: number;
}

export interface Lead {
  leader: Venue;
  follower: Venue;
  lagSeconds: number;
  correlation: number;
}

export interface BookLeanProps extends PanelChrome {
  symbol: string;
  rows: LeanRow[];
  leads: Lead[];
  band?: string;
  bands?: string[];
  link?: LinkGroup;
  width?: number;
  height?: number;
}

function leadText(lead: Lead): string {
  const r = `r ${lead.correlation.toFixed(2)}`;
  return lead.lagSeconds === 0
    ? `${lead.leader} and ${lead.follower} move together · ${r}`
    : `${lead.leader} leads ${lead.follower} by ${lead.lagSeconds}s · ${r}`;
}

export function bookLeanView({
  symbol, rows, leads, band = '50bp', bands = ['10bp', '50bp', '1%'], link = 'amber', width = 320, height = 380,
  expanded, menu,
}: BookLeanProps) {
  return panelView(
    { title: 'Lean', symbol, link, width, height, expanded, menu },
    toolbarView(
      tabsView({ tabs: bands, active: band, label: 'Band' }),
      h('span', { class: 'ob-spacer' }),
      h('span', { class: 'ob-toolbar__note' }, 'bids vs asks'),
    ),
    columnsView([{ label: 'Venue', width: 40 }, { label: 'Asks ← → Bids', width: 150 }, { label: '' }, { label: 'Micro', width: 70, align: 'end' }]),
    h('div', { class: 'ob-lean__rows', role: 'rowgroup' },
      rows.map((row) => {
        const lean = row.imbalance ?? 0;
        return h('div', { class: 'ob-lean__row ob-num', role: 'row' },
          h('span', { class: 'ob-lean__venue', role: 'cell' }, venueTagView({ venue: row.venue })),
          h('span', { class: 'ob-lean__meter', role: 'cell', title: row.imbalance === null ? 'nothing in the band' : `imbalance ${lean.toFixed(2)}` },
            h('span', { class: 'ob-lean__bar', 'data-side': lean < 0 ? 'ask' : 'bid', style: `--lean: ${(Math.abs(lean) * 50).toFixed(1)}%` }),
            h('span', { class: `ob-lean__value ob-${lean < 0 ? 'down' : 'up'}` }, row.imbalance === null ? '—' : (lean > 0 ? '+' : '') + lean.toFixed(2).replace('-', '−')),
          ),
          h('span', { class: 'ob-spacer' }),
          h('span', { class: `ob-lean__micro ob-${row.micropriceBps < 0 ? 'down' : 'up'}`, role: 'cell' }, bps(row.micropriceBps)),
        );
      }),
    ),
    h('footer', { class: 'ob-lean__leads' },
      h('span', { class: 'ob-muted' }, 'Who moves first · last 15 min'),
      leads.length
        ? h('ul', { class: 'ob-lean__lead-list' }, leads.map((lead) => h('li', { class: 'ob-lean__lead ob-num' }, leadText(lead))))
        : h('p', { class: 'ob-empty' }, 'Not enough quotes side by side yet.'),
    ),
  );
}
