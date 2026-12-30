import { expect, test } from '@playwright/test'
import { diagramFaults, drop, example, port, run, start, studio, values, wire } from './helpers'

test('Lab 2: add, assign and remove a storage branch, and compare the runs', async ({ page }) => {
  await start(page)
  await example(page, 'labs/lab2-starter')
  expect((await run(page)).status).toBe('success')
  const alone = await values(page, 'bat.p')
  await page.getByTestId('keep-run').check()

  const box = (await page.getByTestId('canvas').boundingBox())!
  const sc = await drop(page, 'microgrid.supercapacitor', box.width * 0.45, box.height - 60)
  const p = (await port(page, sc, 'bus').boundingBox())!,
    bus = (await page.getByTestId('block-bus').boundingBox())!
  await page.mouse.move(p.x + p.width / 2, p.y + p.height / 2)
  await page.mouse.down()
  await page.mouse.move(bus.x + bus.width * 0.6, bus.y + bus.height / 2 + 30, { steps: 5 })
  await page.mouse.move(bus.x + bus.width * 0.6, bus.y + bus.height / 2, { steps: 5 })
  await page.mouse.up()
  expect(
    await studio(
      page,
      `Object.values(s.doc.wires).some(w => [w.from.block, w.to.block].includes('${sc}') && [w.from.block, w.to.block].includes('bus'))`,
    ),
  ).toBe(true)

  await page.getByTestId('block-ems').click()
  await page.getByTestId('param-policy').selectOption('hybrid')
  const name = await studio(page, `s.doc.blocks['${sc}'].name`)
  await page.getByLabel(`Role of ${name}`).selectOption('fast')
  expect(await studio(page, `s.doc.blocks.ems.params.assignments`)).toEqual({ [sc]: 'fast' })
  expect((await run(page)).status).toBe('success')
  // the battery now ramps instead of stepping
  const shared = await values(page, 'bat.p'),
    at = (q: any, t: number) => q.v[q.t.findIndex((x: number) => x >= t)]
  expect(at(alone, 20.5) - at(alone, 19.9)).toBeGreaterThan(3000)
  expect(at(shared, 20.5) - at(shared, 19.9)).toBeLessThan(1000)
  await page.getByTestId('tab-energy').click()
  await expect(page.getByTestId('ledger')).toContainText('Comparison')
  await expect(page.getByTestId('ledger')).toContainText('Unaccounted')
  await page.screenshot({ path: '../build/evidence/lab2-energy.png' })
  await page.getByTestId('tab-scopes').click()
  await page.screenshot({ path: '../build/evidence/lab2-scopes.png' })

  // removing the branch leaves a clear note about its old role, and the model still runs
  await page.getByTestId(`block-${sc}`).click()
  await page.keyboard.press('Delete')
  await page.getByTestId('tab-problems').click()
  await expect(page.getByTestId('problems')).toBeVisible()
  await page.getByTestId('block-ems').click()
  await page.getByRole('button', { name: 'Remove', exact: true }).click()
  await page.getByTestId('param-policy').selectOption('rule')
  await expect
    .poll(() =>
      studio(
        page,
        `s.checkedRevision === s.revision && s.diagnostics.filter(d => d.severity !== 'info').length`,
      ),
    )
    .toBe(0)
  expect((await run(page)).status).toBe('success')
  const again = await values(page, 'bat.p')
  expect(Math.max(...again.v.map((v, i) => Math.abs(v - alone.v[i])))).toBeLessThan(1e-6)
})

test('Energy dispatch and the wind cycle open, run and draw', async ({ page }) => {
  await start(page)
  for (const f of [
    'microgrid/one-day-dispatch',
    'microgrid/awe-predictive',
    'microgrid/reversible-drive',
    'microgrid/branch-taken-apart',
    'labs/lab2-solution',
    'control/rc-circuit',
    'control/motor-speed',
    'control/pendulum',
    'labs/lab1-pi',
  ]) {
    await example(page, f)
    expect(await studio(page, `s.diagnostics.filter(d => d.severity !== 'info')`)).toEqual([])
    await page.waitForTimeout(150)
    expect.soft(await diagramFaults(page), f).toEqual([])
    expect((await run(page)).status).toBe('success')
    await expect(page.getByText('Loading traces')).toBeHidden()
    await page.screenshot({ path: `../build/evidence/${f.split('/')[1]}.png` })
  }
})
