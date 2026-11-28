import path from 'node:path';
import { mergeConfig } from 'vite';
import base from '../../vite.config';

// Explicit, separate build. Never included in the application's normal build.
export default mergeConfig(base, {
  build: { outDir: 'dist-perf-qa', rolldownOptions: { input: path.resolve(__dirname, 'qa.html') } },
});
