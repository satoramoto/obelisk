import type { Meta, StoryObj } from '@storybook/react-vite';
import { Desk } from '../components';

const meta: Meta = { title: 'Layouts', parameters: { layout: 'fullscreen' } };
export default meta;

/** Figma: Layouts / Desk 1920 (read-only). */
export const DeskReadOnly: StoryObj = { name: 'Desk', render: () => <Desk editing={false} /> };

/** Figma: Desk in Edit layout mode: every panel outlined to be moved. */
export const DeskEditing: StoryObj = { name: 'Desk · Edit layout', render: () => <Desk editing /> };

/** The Chart's Expand: it fills the Desk under the strip; its header reads Restore. */
export const DeskExpanded: StoryObj = { name: 'Desk · Chart expanded', render: () => <Desk expanded="chart" /> };

/** The Chart's More: its menu open under the header, with markets, link groups and Expand. */
export const DeskMenu: StoryObj = { name: 'Desk · Chart menu', render: () => <Desk menu="chart" /> };

/** The Arbitrage layout: one coin across exchanges. The edge at each size and its gaps in the middle,
 * each book's lean and the order book on the right. */
export const DeskArbitrage: StoryObj = { name: 'Desk · Arbitrage', render: () => <Desk layout="Arbitrage" /> };

export const DeskRelative: StoryObj = { name: 'Desk · Relative to BTC expanded', render: () => <Desk expanded="relative" /> };
