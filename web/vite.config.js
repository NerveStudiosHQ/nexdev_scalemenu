import { defineConfig } from 'vite';
import vue from '@vitejs/plugin-vue';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));

export default defineConfig(({ mode }) => ({
  root: __dirname,
  plugins: [vue()],
  base: './',
  build: {
    outDir: path.resolve(__dirname, 'build'),
    emptyOutDir: true,
    cssCodeSplit: false,
    sourcemap: mode === 'development',
    minify: mode !== 'development',
    rollupOptions: {
      input: path.resolve(__dirname, 'index.html'),
      output: {
        entryFileNames: 'app.js',
        chunkFileNames: 'app-[name].js',
        assetFileNames: (info) => (info.name && info.name.endsWith('.css') ? 'app.css' : 'assets/[name][extname]'),
      },
    },
  },
}));
