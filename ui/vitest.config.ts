import { defineConfig } from 'vitest/config';
import react from '@vitejs/plugin-react';

// Every story drawn on a virtual DOM, and the goldens (markup and CSS Rails will match).
export default defineConfig({
  plugins: [react()],
  test: { environment: 'jsdom', include: ['src/**/*.test.{ts,tsx}'], css: false },
});
