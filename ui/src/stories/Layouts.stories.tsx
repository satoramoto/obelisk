import type { Meta, StoryObj } from '@storybook/react-vite';
import { Desk } from '../components';

const meta: Meta = { title: 'Layouts', parameters: { layout: 'fullscreen' } };
export default meta;

/** Figma: Layouts / Desk 1920 (read-only). */
export const DeskReadOnly: StoryObj = { name: 'Desk', render: () => <Desk editing={false} /> };

/** Figma: Desk in Edit layout mode: every panel outlined to be moved. */
export const DeskEditing: StoryObj = { name: 'Desk · Edit layout', render: () => <Desk editing /> };
