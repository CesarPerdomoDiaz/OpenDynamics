import { readFileSync } from 'node:fs'
import { expect, test } from '@playwright/test'
import { drop, example, port, run, setParam, start, studio, values, wire } from './helpers'

test('draw a circuit with three phases on one wire, show a single phase, and run it', async ({ page }) => {
  await start(page)
  const wave = await drop(page, 'library.three_phase_sine', 40, 150),
    grid = await drop(page, 'library.three_phase_voltage_source', 240, 150),
    load = await drop(page, 'library.three_phase_load', 460, 240),
    earth = await drop(page, 'electrical.ground', 240, 330)
  await wire(page, [wave, 'phases'], [grid, 'voltage'])
  await wire(page, [grid, 'abc'], [load, 'abc'])
  await wire(page, [grid, 'n'], [earth, 'p'])
  expect(await page.locator('.wire.phases').count()).toBe(1)
  // a pin with three phases takes no single wire, and the reason is said
  const before = await studio(page, 'Object.keys(s.doc.wires).length')
  await wire(page, [load, 'abc'], [earth, 'p'])
  expect(await studio(page, 'Object.keys(s.doc.wires).length')).toBe(before)
  // the single phases are there when they are asked for
  await expect(port(page, load, 'a')).toHaveCount(0)
  await page.getByTestId(`block-${load}`).click()
  await page.getByText('Single phases', { exact: true }).click()
  await page.getByTestId('show-a').check()
  await expect(port(page, load, 'a')).toBeVisible()
  await page.getByTestId('horizon').fill('0.04')
  await page.getByTestId('horizon').press('Enter')
  expect((await run(page)).status).toBe('success')
  expect((await values(page, `${load}.current[1]`)).max).toBeGreaterThan(1)
})

test('a drawn converter: other values, and an open pin is explained', async ({ page }) => {
  await start(page)
  await example(page, 'electrical/buck-converter')
  const r = await run(page)
  expect(r.status).toBe('success')
  expect((await values(page, 'load.voltage')).last).toBeGreaterThan(9.8)
  await setParam(page, 'duty', 'value', '0.6')
  await run(page)
  expect((await values(page, 'load.voltage')).last).toBeGreaterThan(13)
  // the drawing as text, for use without the program
  const file = page.waitForEvent('download')
  await page.getByRole('button', { name: 'File', exact: true }).click()
  await page.getByText('Export circuit as text').click()
  const text = readFileSync((await (await file).path())!, 'utf8')
  expect(text).toContain('valve = IdealSwitch')
  expect(text).toContain('supply_voltage [V] from supply_value.y')
  const w = await studio(
    page,
    `Object.entries(s.doc.wires).find(([, w]) => w.to.block === 'load' || w.from.block === 'load')[0]`,
  )
  await page.evaluate((id) => {
    const s = (window as any).studio.state()
    s.select([], [id])
    s.removeSelected()
  }, w)
  await expect
    .poll(() => studio(page, `s.diagnostics.map(d => d.message).join(' ')`), { timeout: 30_000 })
    .toContain('is not connected')
})

test('a newcomer is helped: a ground at a click, a plot without a scope, and no invisible wires', async ({
  page,
}) => {
  await start(page)
  const value = await drop(page, 'control.constant', 120, 120),
    supply = await drop(page, 'library.voltage_source', 300, 220),
    load = await drop(page, 'library.resistor', 520, 220)
  await wire(page, [value, 'y'], [supply, 'voltage'])
  await wire(page, [supply, 'p'], [load, 'n'])
  await wire(page, [supply, 'n'], [load, 'p'])
  await page.getByTestId('tab-problems').click()
  await page.getByRole('button', { name: 'Add a Ground' }).click()
  await expect
    .poll(() => studio(page, 's.checkedRevision === s.revision && !s.diagnostics.length'), {
      timeout: 30_000,
    })
    .toBe(true)
  await run(page)
  await page.getByTestId(`block-${load}`).click()
  await page.getByTestId('tab-scopes').click()
  await page.getByTestId('plot-selected').click()
  expect(await studio(page, 's.picked')).toContain(`${load}.current`)
  // a wire from a measured value that nobody has ticked
  await page.evaluate((load) => {
    const s = (window as any).studio.state()
    s.add('control.gain', 700, 300, {}, { block: load, port: 'current' })
  }, load)
  await expect(port(page, load, 'current')).toBeVisible()
})
