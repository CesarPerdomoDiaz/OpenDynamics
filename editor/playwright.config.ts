import { defineConfig } from '@playwright/test'

// The tests drive the shipped bundle served by the real launcher and the real Julia worker.
const port = Number(process.env.OD_PORT ?? 8571),
  part = process.env.OD_PART ?? 'e2e'
export default defineConfig({
  testDir: 'test',
  outputDir: `../build/e2e-results/${part}`,
  timeout: 90_000,
  expect: { timeout: 20_000 },
  workers: 1,
  retries: 0,
  reporter: [['list'], ['json', { outputFile: `../build/evidence/${part}.json` }]],
  use: {
    baseURL: `http://127.0.0.1:${port}`,
    channel: process.env.OD_BROWSER ?? 'chrome',
    viewport: { width: 1440, height: 900 },
    actionTimeout: 15_000,
    trace: 'retain-on-failure',
    acceptDownloads: true,
  },
  webServer: {
    command: `julia --startup-file=no --project=server server/server.jl --port ${port} --no-browser`,
    url: `http://127.0.0.1:${port}/`,
    timeout: 60_000,
    reuseExistingServer: false,
    stdout: 'pipe',
    stderr: 'pipe',
    env: {
      OPENDYNAMICS_TOKEN: 'testtoken',
      OPENDYNAMICS_TEST: '1',
      OPENDYNAMICS_HOME: process.env.OD_HOME ?? `../build/${part}-home`,
      OPENDYNAMICS_PLUGINS: process.env.OD_PLUGINS ?? `../build/${part}-home/plugins.json`,
      JULIA_NUM_PRECOMPILE_TASKS: '4',
    },
  },
})
