import { expect, test } from '@playwright/test'
import { drop, example, port, run, setParam, start, studio, values, wire } from './helpers'

test('the nine buses show their load flow, follow a change, and name the bus that cannot be fed', async ({
  page,
}) => {
  await start(page)
  await example(page, 'electrical/nine-bus-grid')
  const bus5 = page.getByTestId('block-bus5')
  await expect(bus5).toContainText('0.9997 pu, −3.7°')
  await expect(page.getByTestId('block-t2')).toContainText('163.0 MW')
  await page.getByRole('button', { name: /^Show the voltages of the buses/ }).click()
  await expect(bus5).not.toContainText('pu')
  await page.getByRole('button', { name: /^Show the voltages of the buses/ }).click()
  const r = await run(page)
  expect(r.status).toBe('success')
  expect((await values(page, 'bus5.v')).min).toBeLessThan(0.7)
  // more load, less voltage; and far too much
  await setParam(page, 'load5', 'P', '200')
  await expect(bus5).toContainText(/0\.9[0-8]\d\d pu/)
  await setParam(page, 'load5', 'P', '900')
  await expect
    .poll(() => studio(page, `s.diagnostics.map(d => d.message).join(' ')`), { timeout: 30_000 })
    .toContain('finds no solution')
  await expect(bus5).not.toContainText('pu')
})

test('draw a small grid by hand', async ({ page }) => {
  await start(page)
  const bus = await drop(page, 'grid.bus', 120, 130),
    town = await drop(page, 'grid.bus', 120, 270),
    line = await drop(page, 'grid.line', 600, 190),
    stiff = await drop(page, 'grid.source', 220, 30),
    load = await drop(page, 'grid.load', 220, 320)
  await wire(page, [line, 'a'], [bus, 'bus'])
  await wire(page, [line, 'b'], [town, 'bus'])
  await wire(page, [stiff, 'bus'], [bus, 'bus'])
  await wire(page, [load, 'bus'], [town, 'bus'])
  expect(await page.locator('.wire.grid').count()).toBe(4)
  await expect(page.getByTestId(`block-${bus}`)).toContainText('1.0000 pu, 0.0°')
  await expect(page.getByTestId(`block-${stiff}`)).toContainText('balances')
  await expect(port(page, line, 'a')).toBeVisible()
  expect((await run(page)).status).toBe('success')
})
