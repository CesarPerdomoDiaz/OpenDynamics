// Pictures of models for people to look at.   node test/shots.mjs <home folder> <output folder> [dark]
import { chromium } from '@playwright/test'
import { spawn, spawnSync } from 'node:child_process'
import { mkdirSync, readdirSync } from 'node:fs'
import { resolve } from 'node:path'
const [home, out, dark] = process.argv.slice(2),
  port = 8740
mkdirSync(out, { recursive: true })
const s = spawn(
  'julia',
  ['--startup-file=no', '--project=server', 'server/server.jl', '--port', String(port), '--no-browser'],
  {
    stdio: 'ignore',
    env: {
      ...process.env,
      OPENDYNAMICS_TOKEN: 'testtoken',
      OPENDYNAMICS_HOME: resolve(home),
      OPENDYNAMICS_PLUGINS: resolve(home, 'plugins.json'),
    },
  },
)
const b = await chromium.launch({ channel: 'chrome' }),
  page = await b.newPage({ viewport: { width: 1440, height: 900 }, colorScheme: dark ? 'dark' : 'light' })
for (;;) {
  try {
    await page.goto(`http://127.0.0.1:${port}/#token=testtoken`)
    break
  } catch {
    await new Promise((r) => setTimeout(r, 50))
  }
}
await page.waitForFunction(() => window.studio?.state().engine === 'ready')
for (const f of readdirSync(home).filter((q) => q.endsWith('.od.json'))) {
  await page.evaluate(async (p) => {
    await window.studio.state().open({ path: p, source: 'home' })
  }, f)
  await page.waitForTimeout(700)
  await page.getByTestId('canvas').screenshot({ path: `${out}/${f.replace('.od.json', '')}.png` })
}
await b.close()
process.platform === 'win32' ? spawnSync('taskkill', ['/pid', String(s.pid), '/t', '/f']) : s.kill()
