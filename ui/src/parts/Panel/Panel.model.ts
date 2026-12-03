// A widget's frame (every Widget/* in Figma): a panel with its header, then the widget's body.
// `reserved` is the v2 slot drawn in v1 (Order Ticket): a dashed, stronger outline.
import { h, cx, type Child } from '../../view';
import { panelHeaderView, type PanelHeaderProps } from '../PanelHeader/PanelHeader.model';

export interface PanelProps extends PanelHeaderProps {
  /** Width and height in px, as the layout grid sizes it; leave out to fill the parent. */
  width?: number;
  height?: number;
  reserved?: boolean;
  label?: string;
}

export function panelView(props: PanelProps, ...body: Child[]) {
  const { width, height, reserved = false, label } = props;
  const size = [width && `width: ${width}px`, height && `height: ${height}px`].filter(Boolean).join('; ');
  return h(
    'section',
    { class: cx('ob-panel', reserved && 'ob-panel--reserved'), style: size || undefined, 'aria-label': label ?? props.title },
    panelHeaderView(props),
    body,
  );
}

/** The strip under a header: tabs on the left, a control or a note on the right. */
export function toolbarView(...children: Child[]) {
  return h('div', { class: 'ob-toolbar' }, children);
}

/** Column headings over a list of rows; each heading takes its width and alignment from `cols`. */
export function columnsView(cols: { label: string; width?: number; align?: 'end' }[]) {
  return h(
    'div',
    { class: 'ob-columns', role: 'row' },
    cols.map((col) =>
      col.width === undefined
        ? h('span', { class: 'ob-spacer' })
        : h('span', { class: 'ob-columns__cell', role: 'columnheader', 'data-align': col.align, style: `width: ${col.width}px` }, col.label),
    ),
  );
}

/** What the Desk sets on a widget's frame: whether it fills the Desk, and its menu while open. */
export type PanelChrome = Pick<PanelHeaderProps, 'expanded' | 'menu'>;
