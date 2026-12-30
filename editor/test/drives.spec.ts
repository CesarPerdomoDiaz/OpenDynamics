import { expect, test } from '@playwright/test'
import { drop, example, run, setParam, start, studio, values, wire } from './helpers'

test('draw a motor on the grid with a fan, wire it, run it and see it speed up', async ({ page }) => {
  await start(page)
  const grid = await drop(page, 'ac.grid', 140, 120),
    motor = await drop(page, 'machine.induction', 340, 120),
    fan = await drop(page, 'shaft.load', 560, 120)
  await wire(page, [grid, 'ac'], [motor, 'ac'])
  await wire(page, [motor, 'shaft'], [fan, 'shaft'])
  expect(await studio(page, 'Object.keys(s.doc.wires).length')).toBe(2)
  // a shaft does not fit on a three-phase terminal
  await wire(page, [fan, 'shaft'], [grid, 'ac'])
  expect(await studio(page, 'Object.keys(s.doc.wires).length')).toBe(2)
  await setParam(page, fan, 'T', '30')
  await page.getByTestId('horizon').fill('1')
  await page.getByTestId('horizon').press('Enter')
  const r = await run(page)
  expect(r.status).toBe('success')
  const w = await values(page, `${motor}.w`)
  expect(w.last).toBeGreaterThan(145)
  expect(w.last).toBeLessThan(157.1)
  expect(await page.locator('.wire.ac').count()).toBe(1)
  expect(await page.locator('.wire.shaft').count()).toBe(1)
})

test('a motor without a source is explained, and the toolbar opens what it says', async ({ page }) => {
  await start(page)
  await drop(page, 'machine.induction', 300, 120)
  await expect
    .poll(() => studio(page, `s.diagnostics.map(d => d.code)`), { timeout: 30_000 })
    .toContain('no-source')
  await page.getByRole('button', { name: 'State what the model must do' }).click()
  await expect(page.getByTestId('tab-checks')).toHaveAttribute('aria-selected', 'true')
  await page.getByRole('button', { name: 'State what the model must do' }).click()
  await expect(page.getByTestId('tab-checks')).toHaveAttribute('aria-selected', 'false')
})

test('the electric car returns energy when it brakes', async ({ page }) => {
  await start(page)
  await example(page, 'vehicle/electric-car')
  await run(page)
  const kept = (await values(page, 'battery.used')).last
  await setParam(page, 'driver', 'Tregen', '0')
  await run(page)
  expect((await values(page, 'battery.used')).last).toBeGreaterThan(1.15 * kept)
  await page.getByTestId('tab-energy').click()
  await expect(page.locator('.energy')).toContainText('Shaft of')
})
