import type { Decorator, Preview } from '@storybook/react-vite';
import '@fontsource/geist-sans/400.css';
import '@fontsource/geist-sans/500.css';
import '@fontsource/geist-sans/600.css';
import '@fontsource/geist-mono/400.css';
import '@fontsource/geist-mono/500.css';
import '../src/styles.css';

// Dark first, as the Figma file is; Light from the toolbar (the file's Light mode variables).
const withTheme: Decorator = (Story, context) => (
  <div className="ob-app" data-theme={context.globals.theme ?? 'dark'} style={{ minHeight: '100vh', padding: context.parameters.layout === 'fullscreen' ? 0 : 24 }}>
    <Story />
  </div>
);

const preview: Preview = {
  globalTypes: {
    theme: {
      description: 'Colour mode',
      toolbar: { title: 'Theme', icon: 'mirror', items: [{ value: 'dark', title: 'Dark' }, { value: 'light', title: 'Light' }], dynamicTitle: true },
    },
  },
  initialGlobals: { theme: 'dark' },
  decorators: [withTheme],
  parameters: { options: { storySort: { order: ['Foundations', 'Parts', 'Widgets', 'Layouts'] } }, layout: 'padded', controls: { expanded: true }, a11y: { test: 'todo' }, backgrounds: { disable: true } },
};
export default preview;
