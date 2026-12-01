// Widget/Order Ticket: the reserved slot for order entry. v1 draws it disabled (dashed outline,
// the form at half opacity) so layouts keep room for it. In v2 it follows its link group and
// prefills from clicks on the book and chart.
import { h } from '../../view';
import { icon } from '../../icons';
import { price } from '../../format';
import { panelView } from '../../parts/Panel/Panel.model';
import { tabsView } from '../../parts/Tabs/Tabs.model';
import type { LinkGroup } from '../../parts/PanelHeader/PanelHeader.model';

export interface OrderTicketProps {
  symbol: string;
  base: string;
  quote: string;
  last: number;
  side?: 'buy' | 'sell';
  type?: 'Limit' | 'Market' | 'Stop';
  link?: LinkGroup;
  width?: number;
  height?: number;
  decimals?: number;
}

function fieldView(label: string, value: string, unit: string) {
  return h('label', { class: 'ob-field' },
    h('span', { class: 'ob-field__label' }, label),
    h('span', { class: 'ob-field__box' },
      h('input', { class: 'ob-field__input ob-num', value, disabled: true, 'aria-label': label }),
      h('span', { class: 'ob-field__unit' }, unit),
    ),
  );
}

export function orderTicketView({
  symbol, base, quote, last, side = 'buy', type = 'Limit', link = 'amber', width = 300, height = 420, decimals = 2,
}: OrderTicketProps) {
  return panelView(
    { title: 'Order Ticket', symbol, link, width, height, reserved: true },
    h('form', { class: 'ob-ticket', 'aria-disabled': 'true' },
      h('fieldset', { class: 'ob-ticket__form', disabled: true },
        h('div', { class: 'ob-ticket__side', role: 'radiogroup', 'aria-label': 'Side' },
          (['buy', 'sell'] as const).map((s) =>
            h('button', { type: 'button', class: 'ob-ticket__side-option', 'data-side': s, role: 'radio', 'aria-checked': s === side ? 'true' : 'false' }, s === 'buy' ? 'Buy' : 'Sell'),
          ),
        ),
        tabsView({ tabs: ['Limit', 'Market', 'Stop'], active: type, label: 'Order type' }),
        fieldView('Price', price(last, decimals), quote),
        fieldView('Amount', price(0, 4), base),
        fieldView('Total', price(0, 2), quote),
        h('span', { class: 'ob-spacer' }),
      ),
      h('button', { type: 'submit', class: 'ob-ticket__submit', disabled: true }, icon('lock', 14), 'Trading arrives in v2'),
    ),
  );
}
