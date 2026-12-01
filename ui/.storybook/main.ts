import type { StorybookConfig } from '@storybook/react-vite';

// Obelisk's Storybook: its parts and widgets drawn from the Figma file
// (https://www.figma.com/design/At7BQnHOCxu2OsdHH2gMQD) on sample data, before Rails draws them.
const config: StorybookConfig = {
  stories: ['../src/**/*.stories.@(ts|tsx)'],
  addons: ['@storybook/addon-docs', '@storybook/addon-a11y'],
  framework: { name: '@storybook/react-vite', options: {} },
  core: { disableTelemetry: true },
};
export default config;
