// A row of tabs (Figma: Tab, State=Active|Inactive): intervals, venues, layouts, list filters.
import { h } from '../../view';

export interface TabsProps {
  tabs: string[];
  active?: string;
  label: string;
}

export function tabView(label: string, active: boolean) {
  return h('button', { type: 'button', class: 'ob-tab', role: 'tab', 'aria-selected': active ? 'true' : 'false' }, label);
}

export function tabsView({ tabs, active, label }: TabsProps) {
  return h('div', { class: 'ob-tabs', role: 'tablist', 'aria-label': label }, tabs.map((tab) => tabView(tab, tab === active)));
}
