import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import tailwindcss from '@tailwindcss/vite';
import path from 'node:path';

export default defineConfig({
  base: process.env.VITE_BASE_PATH || '/',
  plugins: [react(), tailwindcss()],
  resolve: {
    alias: {
      '@data': path.resolve(__dirname, '../shared/data'),
      '@': path.resolve(__dirname, './src'),
    },
  },
  build: {
    rollupOptions: {
      output: {
        manualChunks: {
          'vendor-react': ['react', 'react-dom'],
          'vendor-icons': ['lucide-react'],
          'catalog-data': [
            path.resolve(__dirname, '../shared/data/exercises.json'),
            path.resolve(__dirname, '../shared/data/equipment.json'),
            path.resolve(__dirname, '../shared/data/gyms.json'),
            path.resolve(__dirname, '../shared/data/programs.json'),
            path.resolve(__dirname, '../shared/data/warmups_cooldowns.json'),
          ],
        },
      },
    },
  },
  server: {
    host: true,
    port: 5173,
    fs: {
      allow: [path.resolve(__dirname, '..')],
    },
  },
});
