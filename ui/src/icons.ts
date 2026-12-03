// The Figma file's icons (Components page, Icon/*), exported as SVG. Paths are unchanged; their
// fill and stroke are currentColor so they take the text colour around them (the file draws them
// in text/secondary). 16 × 16 on a 16 grid; the caller sets the size.
import { h, type ElementNode } from './view';

type Shape = { d: string; mode: 'fill' | 'stroke'; width?: number; cap?: boolean; join?: boolean };

const dot = (d: string): Shape => ({ d, mode: 'fill' });

const ICONS = {
  drag: [
    'M6 5.25C6.69036 5.25 7.25 4.69036 7.25 4C7.25 3.30964 6.69036 2.75 6 2.75C5.30964 2.75 4.75 3.30964 4.75 4C4.75 4.69036 5.30964 5.25 6 5.25Z',
    'M10 5.25C10.6904 5.25 11.25 4.69036 11.25 4C11.25 3.30964 10.6904 2.75 10 2.75C9.30964 2.75 8.75 3.30964 8.75 4C8.75 4.69036 9.30964 5.25 10 5.25Z',
    'M6 9.25C6.69036 9.25 7.25 8.69036 7.25 8C7.25 7.30964 6.69036 6.75 6 6.75C5.30964 6.75 4.75 7.30964 4.75 8C4.75 8.69036 5.30964 9.25 6 9.25Z',
    'M10 9.25C10.6904 9.25 11.25 8.69036 11.25 8C11.25 7.30964 10.6904 6.75 10 6.75C9.30964 6.75 8.75 7.30964 8.75 8C8.75 8.69036 9.30964 9.25 10 9.25Z',
    'M6 13.25C6.69036 13.25 7.25 12.6904 7.25 12C7.25 11.3096 6.69036 10.75 6 10.75C5.30964 10.75 4.75 11.3096 4.75 12C4.75 12.6904 5.30964 13.25 6 13.25Z',
    'M10 13.25C10.6904 13.25 11.25 12.6904 11.25 12C11.25 11.3096 10.6904 10.75 10 10.75C9.30964 10.75 8.75 11.3096 8.75 12C8.75 12.6904 9.30964 13.25 10 13.25Z',
  ].map(dot),
  more: [
    'M3.5 9.25C4.19036 9.25 4.75 8.69036 4.75 8C4.75 7.30964 4.19036 6.75 3.5 6.75C2.80964 6.75 2.25 7.30964 2.25 8C2.25 8.69036 2.80964 9.25 3.5 9.25Z',
    'M8 9.25C8.69036 9.25 9.25 8.69036 9.25 8C9.25 7.30964 8.69036 6.75 8 6.75C7.30964 6.75 6.75 7.30964 6.75 8C6.75 8.69036 7.30964 9.25 8 9.25Z',
    'M12.5 9.25C13.1904 9.25 13.75 8.69036 13.75 8C13.75 7.30964 13.1904 6.75 12.5 6.75C11.8096 6.75 11.25 7.30964 11.25 8C11.25 8.69036 11.8096 9.25 12.5 9.25Z',
  ].map(dot),
  expand: [{ d: 'M12.5 6.5V3.5H9.5M12.5 3.5L9 7M3.5 9.5V12.5H6.5M3.5 12.5L7 9', mode: 'stroke', width: 1.3, cap: true, join: true }],
  collapse: [{ d: 'M9.5 3.5V6.5H12.5M9.5 6.5L13 3M6.5 12.5V9.5H3.5M6.5 9.5L3 13', mode: 'stroke', width: 1.3, cap: true, join: true }],
  chevron: [{ d: 'M4.5 6.5L8 10L11.5 6.5', mode: 'stroke', width: 1.4, cap: true, join: true }],
  search: [
    { d: 'M11.25 7C11.25 9.34721 9.34721 11.25 7 11.25C4.65279 11.25 2.75 9.34721 2.75 7C2.75 4.65279 4.65279 2.75 7 2.75C9.34721 2.75 11.25 4.65279 11.25 7Z', mode: 'stroke', width: 1.3 },
    { d: 'M10.25 10.25L13 13', mode: 'stroke', width: 1.3, cap: true },
  ],
  lock: [
    { d: 'M5 7H11C11.6904 7 12.25 7.55964 12.25 8.25V12C12.25 12.6904 11.6904 13.25 11 13.25H5C4.30964 13.25 3.75 12.6904 3.75 12V8.25C3.75 7.55964 4.30964 7 5 7Z', mode: 'stroke', width: 1.3 },
    { d: 'M5.5 7V5.25C5.5 4.58696 5.76339 3.95107 6.23223 3.48223C6.70107 3.01339 7.33696 2.75 8 2.75C8.66304 2.75 9.29893 3.01339 9.76777 3.48223C10.2366 3.95107 10.5 4.58696 10.5 5.25V7', mode: 'stroke', width: 1.3 },
  ],
  plus: [{ d: 'M8 3.5V12.5M3.5 8H12.5', mode: 'stroke', width: 1.4, cap: true }],
  layout: [
    { d: 'M4.25 2.75H11.75C12.5784 2.75 13.25 3.42157 13.25 4.25V11.75C13.25 12.5784 12.5784 13.25 11.75 13.25H4.25C3.42157 13.25 2.75 12.5784 2.75 11.75V4.25C2.75 3.42157 3.42157 2.75 4.25 2.75Z', mode: 'stroke', width: 1.3 },
    { d: 'M7 2.75V13.25M7 8H13.25', mode: 'stroke', width: 1.3 },
  ],
} satisfies Record<string, Shape[]>;

export type IconName = keyof typeof ICONS;
export const iconNames = Object.keys(ICONS) as IconName[];

/** An icon at `size` px, decorative unless given a `label`. */
export function icon(name: IconName, size = 16, label?: string): ElementNode {
  return h(
    'svg',
    {
      class: 'ob-icon',
      width: size,
      height: size,
      viewBox: '0 0 16 16',
      fill: 'none',
      'aria-hidden': label ? undefined : 'true',
      role: label ? 'img' : undefined,
      'aria-label': label,
    },
    (ICONS[name] as Shape[]).map((shape) =>
      shape.mode === 'fill'
        ? h('path', { d: shape.d, fill: 'currentColor' })
        : h('path', {
            d: shape.d,
            stroke: 'currentColor',
            'stroke-width': shape.width,
            'stroke-linecap': shape.cap ? 'round' : undefined,
            'stroke-linejoin': shape.join ? 'round' : undefined,
          }),
    ),
  );
}

/** The Obelisk mark from the App Bar (Logo/Mark), in the accent colour. */
export function obeliskMark(): ElementNode {
  return h(
    'svg',
    { class: 'ob-mark', width: 14, height: 22, viewBox: '0 0 14 22', fill: 'none', 'aria-hidden': 'true' },
    h('path', { d: 'M7 0.5L10.5 4.5L9.6 21.5H4.4L3.5 4.5L7 0.5Z', fill: 'currentColor' }),
  );
}
