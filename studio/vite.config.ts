import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

export default defineConfig({
  plugins: [react()],
  build: { outDir: 'dist', chunkSizeWarningLimit: 1200, assetsInlineLimit: 0 },
  test: { include: ['src/**/*.test.ts'] },
} as never)
