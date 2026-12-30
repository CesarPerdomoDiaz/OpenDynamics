// Pictures of the whole window with a model open and run, taken from a running server.
//   node test/look.mjs <address with #token=…> <output folder> <example>[,<example>…] [dark] [select=<block>] [scope=<name>] [w=1440] [h=900] [norun]
import { chromium } from '@playwright/test'
import { mkdirSync } from 'node:fs'
const [url, out, list, ...rest] = process.argv.slice(2),
  opt = Object.fromEntries(rest.map((q) => q.split('=')))
mkdirSync(out, { recursive: true })
const b = await chromium.launch({ channel: 'chrome' })
try {
  const page = await b.newPage({
    viewport: { width: Number(opt.w ?? 1440), height: Number(opt.h ?? 900) },
    colorScheme: 'dark' in opt ? 'dark' : 'light',
  })
  page.on('pageerror', (e) => console.log('page error:', e.message))
  await page.goto(url)
  await page.waitForFunction(() => window.studio?.state().engine === 'ready', null, { timeout: 60000 })
  for (const f of list.split(',')) {
    await page.evaluate(async (p) => {
      await window.studio.state().open({ path: p, source: 'example' })
    }, f + '.od.json')
    await page.waitForTimeout(400)
    if (!('norun' in opt)) {
      await page.getByTestId('run').click()
      await page
        .waitForFunction(() => !window.studio.state().running && window.studio.state().runs.length, null, {
          timeout: 60000,
        })
        .catch(() => console.log(f, 'did not finish'))
    }
    await page
      .getByText('Loading traces')
      .waitFor({ state: 'hidden', timeout: 60000 })
      .catch(() => {})
    if (opt.scope)
      await page
        .getByRole('tab', { name: opt.scope })
        .or(page.getByRole('button', { name: opt.scope }))
        .first()
        .click()
    if (opt.select) await page.evaluate((id) => window.studio.state().select([id]), opt.select)
    await page.waitForTimeout(700)
    console.log(
      f,
      await page.getByTestId('status').textContent(),
      await page.evaluate(() => JSON.stringify(window.studio.state().diagnostics.map((d) => d.message))),
    )
    await page.screenshot({ path: `${out}/${f.replaceAll('/', '-')}${'dark' in opt ? '-dark' : ''}.png` })
  }
} finally {
  await b.close()
}
