import { execFileSync } from 'node:child_process'
import { mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { expect, test } from '@playwright/test'
import { home, drop, run, setParam, start, studio, wire } from './helpers'

const exact = (K: number, t: number) => (K / (1 + K)) * (1 - Math.exp(-(1 + K) * t))
const readCsv = (text: string) => {
  const rows = text
    .trim()
    .split('\n')
    .filter((l) => !l.startsWith('#'))
    .map((l) => l.split(','))
  return { head: rows[0], rows: rows.slice(1).map((r) => r.map(Number)) }
}

test('G01, C01, C02: build the first loop on a blank canvas, compare gains, save, reopen and replay', async ({
  page,
}) => {
  rmSync(home + '/first loop é.od.json', { force: true })
  await start(page)
  const ref = await drop(page, 'control.step', 120, 160),
    err = await drop(page, 'control.sum', 260, 160),
    gain = await drop(page, 'control.gain', 400, 160)
  const plant = await drop(page, 'control.first_order', 560, 160),
    scope = await drop(page, 'control.scope', 760, 160)
  await wire(page, [ref, 'y'], [err, 'u1'])
  await wire(page, [err, 'y'], [gain, 'u'])
  await wire(page, [gain, 'y'], [plant, 'u'])
  await wire(page, [plant, 'y'], [scope, 'u1'])
  await wire(page, [plant, 'y'], [err, 'u2']) // feedback into the negative input
  expect(await studio(page, 'Object.keys(s.doc.wires).length')).toBe(5)
  await setParam(page, gain, 'K', '2')
  await page.getByTestId('horizon').fill('5')
  await page.getByTestId('horizon').press('Enter')

  const first = await run(page)
  expect(first.status).toBe('success')
  const sig = `${plant}.y`
  const fetchCsv = async () => {
    await page.getByTestId('tab-runs').click()
    const [d] = await Promise.all([page.waitForEvent('download'), page.getByTestId('export-csv').click()])
    const text = readFileSync(await d.path(), 'utf8')
    await page.getByTestId('tab-scopes').click()
    return text
  }
  const csv1 = await fetchCsv(),
    a = readCsv(csv1),
    k = a.head.findIndex((h) => h.startsWith(sig))
  expect(Math.max(...a.rows.map((r) => Math.abs(r[k] - exact(2, r[0]))))).toBeLessThan(1e-6)
  await expect(page.getByTestId('plot').locator('canvas')).toBeVisible()

  // overlay a second gain without recompiling
  await page.getByTestId('keep-run').check()
  await setParam(page, gain, 'K', '4')
  await expect(page.getByTestId('stale')).toBeVisible()
  const second = await run(page)
  expect(second.meta.structuralCacheHit).toBe(true)
  await expect(page.getByTestId('stale')).toBeHidden()
  await expect(page.getByTestId('run-chip')).toHaveCount(2)
  await expect(page.locator('.readout tbody tr')).toHaveCount(2)
  const b = readCsv(await fetchCsv())
  expect(Math.abs(b.rows.at(-1)![k] - 0.8)).toBeLessThan(1e-6)
  expect(b.rows[0][k]).toBe(0)

  await page.screenshot({ path: '../build/evidence/first-loop.png' })

  // moving a block changes neither the results nor the program
  const box = (await page.getByTestId(`block-${scope}`).boundingBox())!
  const layout0 = await studio(page, `s.doc.layout.${scope}`)
  await page.mouse.move(box.x + 30, box.y + 30)
  await page.mouse.down()
  await page.mouse.move(box.x + 90, box.y + 80, { steps: 5 })
  await page.mouse.up()
  await expect.poll(() => studio(page, `s.doc.layout.${scope}.x`)).not.toBe(layout0.x)
  await expect(page.getByTestId('stale')).toBeHidden()
  const third = await run(page)
  expect(third.meta.structuralCacheHit).toBe(true)
  expect(third.meta.modelDigest).toBe(second.meta.modelDigest)

  // undo and redo walk through the move and the gain
  await page.keyboard.press('Control+z')
  expect(await studio(page, `s.doc.layout.${scope}`)).toEqual(layout0)
  await page.keyboard.press('Control+z')
  expect(await studio(page, `s.doc.blocks.${gain}.params.K`)).toEqual([2])
  await page.keyboard.press('Control+y')
  await page.keyboard.press('Control+y')
  expect(await studio(page, `s.doc.blocks.${gain}.params.K`)).toEqual([4])

  // save under a name with a space and an accent, reopen, run again
  await page.keyboard.press('Control+s')
  await page.getByTestId('save-name').fill('first loop é')
  await page.getByTestId('save-ok').click()
  await expect.poll(() => studio(page, 's.file?.path')).toBe('first loop é.od.json')
  const graph = await studio(page, 'JSON.stringify([s.doc.blocks, s.doc.wires, s.doc.layout])')
  await page.reload() // straight after saving: nothing may be reported as unsaved
  expect(await studio(page, 's.recovered')).toBe(false)
  await expect.poll(() => studio(page, 's.catalog.length'), { timeout: 60_000 }).toBeGreaterThan(20)
  await page.getByRole('button', { name: 'File', exact: true }).click()
  await page.getByRole('menuitem', { name: 'Open…' }).click()
  await page.getByTestId('file-first loop é.od.json').click()
  await expect.poll(() => studio(page, 'Object.keys(s.doc.blocks).length')).toBe(5)
  const sorted = (s: string) =>
    JSON.stringify(JSON.parse(s), (_k, v) =>
      v && typeof v === 'object' && !Array.isArray(v) ? Object.fromEntries(Object.entries(v).sort()) : v,
    )
  expect(sorted(await studio(page, 'JSON.stringify([s.doc.blocks, s.doc.wires, s.doc.layout])'))).toBe(
    sorted(graph),
  )
  await run(page)
  const gui = await fetchCsv()

  // the same file through the command line, and the exported Julia script
  const dir = home
  mkdirSync(dir, { recursive: true })
  await page.getByTestId('tab-equations').click()
  const [d] = await Promise.all([
    page.waitForEvent('download'),
    page.getByRole('button', { name: 'Export Julia script' }).click(),
  ])
  writeFileSync(`${dir}/replay.jl`, readFileSync(await d.path()))
  execFileSync('julia', [
    '--startup-file=no',
    '--project=..',
    '../bin/opendynamics.jl',
    'run',
    `${dir}/first loop é.od.json`,
    '--csv',
    `${dir}/cli.csv`,
  ])
  execFileSync('julia', ['--startup-file=no', '--project=..', `${dir}/replay.jl`, `${dir}/replay.csv`])
  const G = readCsv(gui)
  for (const f of ['cli.csv', 'replay.csv']) {
    const q = readCsv(readFileSync(`${dir}/${f}`, 'utf8'))
    expect(q.head).toEqual(G.head)
    expect(q.rows.length).toBe(G.rows.length)
    expect(
      Math.max(...q.rows.map((r, i) => Math.max(...r.map((v, j) => Math.abs(v - G.rows[i][j]))))),
    ).toBeLessThanOrEqual(1e-8)
  }
})
