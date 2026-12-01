// Draws every story on a virtual DOM, in both colour modes: a story that throws, logs a React
// error or draws nothing fails here before anyone opens Storybook.
import { describe, expect, it, vi, afterEach } from 'vitest';
import { act } from 'react';
import { composeStories, setProjectAnnotations } from '@storybook/react-vite';
import preview from '../.storybook/preview';
import * as foundations from './stories/Foundations.stories';
import * as parts from './stories/Parts.stories';
import * as widgets from './stories/Widgets.stories';
import * as layouts from './stories/Layouts.stories';

(globalThis as { IS_REACT_ACT_ENVIRONMENT?: boolean }).IS_REACT_ACT_ENVIRONMENT = true;
setProjectAnnotations(preview);

const files = { foundations, parts, widgets, layouts };

afterEach(() => { document.body.innerHTML = ''; vi.restoreAllMocks(); });

for (const theme of ['dark', 'light']) {
  for (const [file, module] of Object.entries(files)) {
    describe(`${file} (${theme})`, () => {
      for (const [name, Story] of Object.entries(composeStories(module as never, { initialGlobals: { theme } })) as [string, { run: (context: { canvasElement: HTMLElement }) => Promise<void> }][]) {
        it(name, async () => {
          const errors = vi.spyOn(console, 'error');
          const host = document.createElement('div');
          document.body.append(host);
          await act(async () => { await Story.run({ canvasElement: host }); });
          expect(host.querySelector(`.ob-app[data-theme="${theme}"]`)?.children.length).toBeGreaterThan(0);
          expect(errors).not.toHaveBeenCalled();
        });
      }
    });
  }
}
