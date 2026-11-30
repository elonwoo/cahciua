import { defineConfig } from 'tsdown';

// Unbundled output mirrors src/, so __dirname-relative lookups keep resolving
// against the repository layout instead of being flattened into one file.
export default defineConfig({
  entry: ['src/index.ts'],
  format: 'esm',
  dts: true,
  clean: true,
  unbundle: true,
  root: 'src',
});
