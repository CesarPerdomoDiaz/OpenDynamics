import { existsSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { expect, test } from '@playwright/test'
import { drop, example, home, menu, run, setParam, start, studio, wire } from './helpers'

const crash = (page: any) =>
  page.evaluate(() => {
    ;(window as any).studio.call('crash').catch(() => {})
  })

test('G02: invalid models are explained at the block and do not run', async ({ page }) => {
  await start(page)
  const sum = await drop(page, 'control.sum', 260, 160),
    a = await drop(page, 'control.gain', 420, 160)
  await wire(page, [sum, 'y'], [a, 'u'])
  await page.getByTestId('tab-problems').click()
  await expect(page.getByTestId('problems')).toContainText('not connected')
  // an algebraic loop names the blocks on it, once every input is connected
  const ref = await drop(page, 'control.constant', 110, 160)
  await wire(page, [ref, 'y'], [sum, 'u1'])
  await wire(page, [a, 'y'], [sum, 'u2'])
  await expect(page.getByTestId('problems')).toContainText(/algebraic/i)
  await expect
    .poll(() => studio(page, `s.diagnostics.find(d => d.code === 'algebraic-loop')?.related.length`))
    .toBe(2)
  await page.getByTestId('problems').getByRole('button').first().click()
  expect(await studio(page, 's.selected.length')).toBe(1)
  const n = await studio(page, 's.runs.length')
  await page.getByTestId('run').click()
  await expect.poll(() => studio(page, 's.running')).toBe(null)
  expect(await studio(page, 's.runs.length')).toBe(n)
  // a value that is not a number never reaches the model
  const before = await studio(page, `s.doc.blocks.${a}.params?.K ?? null`)
  await page.getByTestId(`block-${a}`).click()
  await page.getByTestId('param-K').fill('system("calc")')
  await page.getByTestId('param-K').press('Enter')
  await expect(page.getByTestId('inspector')).toContainText('Enter')
  expect(await studio(page, `s.doc.blocks.${a}.params?.K ?? null`)).toEqual(before)
})

test('G03: cancelling a run keeps the earlier one, and only the newest result is shown', async ({ page }) => {
  await start(page)
  await example(page, 'control/sampled-loop')
  const good = await run(page)
  await page.getByTestId('keep-run').check()
  await page.getByTestId('horizon').fill('500000')
  await page.getByTestId('horizon').press('Enter')
  await page.getByTestId('run').click()
  await expect.poll(() => studio(page, 's.running?.phase')).toBe('running')
  await page.getByTestId('stop').click()
  await expect(page.getByTestId('status')).toHaveText('Cancelled')
  const runs = await studio(page, 's.runs.map(r => ({ id: r.runId, status: r.status }))')
  expect(runs.map((r: any) => r.status)).toEqual(['success', 'cancelled'])
  expect(runs[0].id).toBe(good.runId)

  // live tuning during a long run: the replaced run must never come back over the newer one
  await page.getByTestId('live').check()
  await page.getByTestId('horizon').fill('200000')
  await page.getByTestId('horizon').press('Enter')
  await expect.poll(() => studio(page, 's.running?.phase')).toBe('running')
  await page.getByTestId('horizon').fill('3')
  await page.getByTestId('horizon').press('Enter')
  await expect
    .poll(
      async () =>
        (await studio(page, 's.running')) === null &&
        (await studio(page, 's.runs.at(-1).status')) === 'success',
    )
    .toBe(true)
  await page.waitForTimeout(1500)
  const now = await studio(
    page,
    '({ rev: s.revision, run: s.runs.at(-1).revision, n: s.runs.filter(r => !r.pinned).length })',
  )
  expect(now.run).toBe(now.rev)
  expect(now.n).toBe(1)
  await expect(page.getByTestId('stale')).toBeHidden()
})

test('G03: an engine crash loses no work and the next run succeeds', async ({ page }) => {
  await start(page)
  await example(page, 'labs/lab1-solution')
  await setParam(page, 'gain', 'K', '3')
  await run(page)
  const doc = await studio(page, 'JSON.stringify(s.doc)')
  await crash(page)
  await expect(page.getByText('The engine stopped and is restarting')).toBeVisible()
  await expect.poll(() => studio(page, 's.engine'), { timeout: 40_000 }).toBe('ready')
  expect(await studio(page, 'JSON.stringify(s.doc)')).toBe(doc)
  expect((await run(page)).status).toBe('success')
  // the page itself is closed without saving: the work is offered again
  await page.waitForTimeout(400)
  await page.reload()
  await start(page, true)
  expect(await studio(page, 's.recovered')).toBe(true)
  expect(await studio(page, 's.doc.blocks.gain.params.K')).toEqual([3])
})

test('G03: a diagram from last time is in view again', async ({ page }) => {
  await start(page)
  await page.evaluate(() => {
    const s = (window as any).studio.state()
    const block = (type: string) => ({ type, version: s.types[type].version, name: type, params: {} })
    s.commit({
      ...s.doc,
      blocks: { far: block('control.sine'), farther: block('control.scope') },
      layout: { far: { x: -3000, y: -2000 }, farther: { x: -2700, y: -2000 } },
    })
  })
  await page.waitForTimeout(1500)
  await page.goto('/icon.svg') // the same address again would not load the page anew
  await start(page, true)
  await expect(page.getByText('Your unsaved diagram from last time was restored.')).toBeVisible()
  await expect(page.getByTestId('block-far')).toBeInViewport()
  await expect(page.getByTestId('block-farther')).toBeInViewport()
})

test('G03: saving never destroys the last good file', async ({ page }) => {
  await start(page)
  await example(page, 'labs/lab1-solution')
  const file = `${home}/recovery check.od.json`
  for (const f of [file, file + '.bak']) rmSync(f, { force: true }) // written by an earlier run of this test
  await menu(page, 'File', 'Save as…')
  await page.getByTestId('save-name').fill('recovery check')
  await page.getByTestId('save-ok').click()
  await expect.poll(() => studio(page, 's.dialog === null && s.file?.source')).toBe('home')
  const first = readFileSync(file, 'utf8')
  await setParam(page, 'gain', 'K', '7')
  await page.keyboard.press('Control+s')
  await expect.poll(() => readFileSync(file, 'utf8') !== first).toBe(true)
  expect(readFileSync(file + '.bak', 'utf8')).toBe(first)
  // a damaged file is refused with a reason and the open diagram stays
  writeFileSync(`${home}/damaged.od.json`, first.slice(0, first.length / 2))
  const doc = await studio(page, 'JSON.stringify(s.doc)')
  await menu(page, 'File', 'Open…')
  await page.getByTestId('file-damaged.od.json').click()
  await expect.poll(() => studio(page, `s.toasts.some(t => t.tone === 'error')`)).toBe(true)
  expect(await studio(page, 'JSON.stringify(s.doc)')).toBe(doc)
  expect(existsSync(file)).toBe(true)
})
