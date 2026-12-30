import { expect, test } from '@playwright/test'
import { drop, example, port, run, setParam, start, studio, values, wire } from './helpers'

test('blocks of the electrical library: find, place, set lists and tables, and run', async ({ page }) => {
  await start(page)
  // the groups of the library are closed at first and stand under a heading of their own
  await expect(page.getByRole('heading', { name: 'Electrical library' })).toBeVisible()
  const pulses = page.getByRole('button', { name: 'Pulses', exact: true })
  await expect(pulses).toHaveAttribute('aria-expanded', 'false')
  await pulses.click()
  await expect(page.locator('[data-type="library.bridge_modulator"]')).toBeVisible()

  const signal = await drop(page, 'library.programmed_signal', 140, 120),
    lag = await drop(page, 'library.lead_lag', 400, 120)
  await wire(page, [signal, 'value'], [lag, 'in'])
  await setParam(page, signal, 'times', '0 0 1')
  await setParam(page, signal, 'values', '0 2 2')
  await page.getByTestId(`block-${lag}`).click()
  // a time has to be above zero, and the field says so
  await page.getByTestId('param-lag_time').fill('0')
  await page.getByTestId('param-lag_time').press('Enter')
  await expect(page.getByText('Must be above 0.')).toBeVisible()
  await setParam(page, lag, 'lag_time', '0.1')
  await page.getByTestId('param-limit').selectOption('state')
  await setParam(page, lag, 'upper', '1.5')
  await page.getByTestId('horizon').fill('1')
  await page.getByTestId('horizon').press('Enter')
  expect((await run(page)).status).toBe('success')
  expect((await values(page, `${lag}.out`)).last).toBeCloseTo(1.5, 9)

  // settings that contradict each other are explained at the block
  await setParam(page, lag, 'lead_time', '0.5')
  await expect
    .poll(() => studio(page, `s.diagnostics.map(d => d.message).join(' ')`), { timeout: 30_000 })
    .toContain('a limit on the state is for a lag')
})

test('a circuit as text becomes a block whose terminals follow the text', async ({ page }) => {
  await start(page)
  const c = await drop(page, 'library.circuit_block', 300, 160)
  await page.getByTestId(`block-${c}`).click()
  const text = page.getByTestId('param-circuit')
  await text.fill(
    'circuit 1\nsupply = VoltageSource\nvalve = IdealSwitch\nload = Resistor resistance=5.0\njoin supply.p valve.a\njoin valve.b load.p\nground supply.n load.n',
  )
  await page.getByTestId('param-outputs').fill('load.voltage, load.current')
  await page.getByTestId('param-outputs').press('Enter')
  await expect(port(page, c, 'valve_gate')).toBeVisible({ timeout: 30_000 })
  await expect(port(page, c, 'load_current')).toBeVisible()
  expect(await studio(page, `s.doc.blocks['${c}'].params.outputs`)).toEqual(['load.voltage', 'load.current'])
})

test('a drive with every pulse of its inverter', async ({ page }) => {
  await start(page)
  await example(page, 'electrical/pulsed-drive')
  // several values on one wire
  await expect(port(page, 'motor', 'current')).toHaveAttribute('title', /3 values/)
  expect(await page.locator('.wire.several').count()).toBeGreaterThan(4)
  const r = await run(page)
  expect(r.status).toBe('success')
  expect(r.meta.switchings.pulses).toBeGreaterThan(1000)
  expect((await values(page, 'shaft.speed')).last).toBeGreaterThan(95)
})
