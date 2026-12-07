import type { Meta, StoryObj } from '@storybook/react-vite';
import { Desk } from '../components';
import { BackfillPreview } from './BackfillPreview';
const meta: Meta<typeof Desk> = {
  title: 'Layouts/Desk',
  component: Desk,
  tags: ['autodocs'],
  parameters: {
    layout: 'fullscreen'
  }
};
export default meta;

/** Figma: Layouts / Desk 1920 (read-only). */
export const DeskReadOnly: StoryObj<typeof Desk> = {
  tags: ["happy-path"],
  name: 'Desk',
  args: { editing: false }
};

/** Figma: Desk in Edit layout mode: every panel outlined to be moved. */
export const DeskEditing: StoryObj<typeof Desk> = {
  tags: ["happy-path"],
  name: 'Desk · Edit layout',
  args: { editing: true }
};

/** The Chart's Expand: it fills the Desk under the strip; its header reads Restore. */
export const DeskExpanded: StoryObj<typeof Desk> = {
  tags: ["happy-path"],
  name: 'Desk · Chart expanded',
  args: { expanded: 'chart' }
};

/** The Chart's More: its menu open under the header, with markets, link groups and Expand. */
export const DeskMenu: StoryObj<typeof Desk> = {
  tags: ["happy-path"],
  name: 'Desk · Chart menu',
  args: { menu: 'chart' }
};

/** The Arbitrage layout: one coin across exchanges. The edge at each size and its gaps in the middle,
 * each book's lean and the order book on the right. */
export const DeskArbitrage: StoryObj<typeof Desk> = {
  tags: ["happy-path"],
  name: 'Desk · Arbitrage',
  args: { layout: 'Arbitrage' }
};
export const DeskRelative: StoryObj<typeof Desk> = {
  tags: ["happy-path"],
  name: 'Desk · Relative to BTC expanded',
  args: { expanded: 'relative' }
};
export const Markov: StoryObj<typeof Desk> = {
  name: 'Markov',
  tags: ['happy-path'],
  args: {
    layout: 'Markov'
  }
};

export const DeskBackfill: StoryObj = { name: 'Desk · Backfill', render: () => <BackfillPreview /> };

export const History: StoryObj<typeof Desk> = { tags: ['happy-path'], args: { layout: 'History' } };
