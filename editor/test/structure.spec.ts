import { execFileSync } from 'node:child_process'
import { copyFileSync, mkdirSync, rmSync, writeFileSync } from 'node:fs'
import { expect, test } from '@playwright/test'
import { example, home, menu, run, start, studio, values } from './helpers'

test('G03: grouping blocks into a subsystem keeps the response', async ({ page }) => {
  await start(page)
  await example(page, 'labs/lab1-solution')
  await run(page)
  const flat = await values(page, 'plant.y')
  await page.getByTestId('block-gain').click()
  await page.getByTestId('block-plant').click({ modifiers: ['Shift'] })
  await page.keyboard.press('Control+g')
  const sub = await studio(page, 's.selected[0]')
  expect(await studio(page, `s.doc.blocks['${sub}'].type`)).toBe('core.subsystem')
  await expect
    .poll(() =>
      studio(
        page,
        `s.checkedRevision === s.revision && s.diagnostics.filter(d => d.severity === 'error').length`,
      ),
    )
    .toBe(0)
  expect((await run(page)).status).toBe('success')
  const packed = await values(page, `${sub}/plant.y`)
  expect(packed.t).toEqual(flat.t)
  expect(Math.max(...packed.v.map((v, i) => Math.abs(v - flat.v[i])))).toBeLessThan(1e-12)
  // go inside, change the gain there, and come back
  await page.getByTestId(`block-${sub}`).dblclick()
  await expect(page.getByLabel('Diagram level')).toBeVisible()
  await page.getByTestId('block-gain').click()
  await page.getByTestId('param-K').fill('4')
  await page.getByTestId('param-K').press('Enter')
  await page.screenshot({ path: '../build/evidence/subsystem.png' })
  await page.getByLabel('Diagram level').getByRole('button').first().click()
  const r = await run(page)
  expect(r.meta.structuralCacheHit).toBe(true)
  expect((await values(page, `${sub}/plant.y`)).last).toBeCloseTo(0.8, 6)
})

test('G03: a model that needs an extension says so, and works once it is installed', async ({ page }) => {
  rmSync(`${home}/plugins.json`, { force: true })
  mkdirSync(home, { recursive: true })
  const B = (id: string, type: string, params = {}) => [id, { type, version: 1, name: id, params }]
  await start(page)
  // whatever an earlier attempt loaded is gone after a restart of the engine
  await page.evaluate(() => {
    ;(window as any).studio.call('crash').catch(() => {})
  })
  await expect
    .poll(() => studio(page, `s.engine === 'ready' && !s.types['thermal.room']`), { timeout: 40_000 })
    .toBe(true)
  const doc = await studio(page, 'JSON.parse(JSON.stringify(s.doc))')
  doc.name = 'heated room'
  doc.id = 'heated-room'
  doc.experiment.tStop = 36000
  doc.experiment.outputInterval = 60
  doc.blocks = Object.fromEntries([B('room', 'thermal.room', { T0: 5 }), B('ctl', 'thermal.thermostat')])
  doc.wires = {
    w1: { from: { block: 'room', port: 'T' }, to: { block: 'ctl', port: 'T' } },
    w2: { from: { block: 'ctl', port: 'q' }, to: { block: 'room', port: 'q' } },
  }
  doc.layout = { room: { x: 200, y: 100 }, ctl: { x: 0, y: 100 } }
  writeFileSync(`${home}/heated room.od.json`, JSON.stringify(doc))
  await menu(page, 'File', 'Open…')
  await page.getByTestId('file-heated room.od.json').click()
  await page.getByTestId('tab-problems').click()
  await expect(page.getByTestId('problems')).toContainText('thermal')
  expect(await studio(page, 'Object.keys(s.doc.wires).length')).toBe(2)

  const env = { ...process.env, OPENDYNAMICS_PLUGINS: `${home}/plugins.json` }
  execFileSync(
    'julia',
    [
      '--startup-file=no',
      '--project=server',
      '../bin/opendynamics.jl',
      'plugin',
      'add',
      '../examples/plugins/ThermalBlocks',
    ],
    { env },
  )
  await page.evaluate(() => {
    ;(window as any).studio.call('crash').catch(() => {})
  }) // packages are loaded when the engine starts
  await expect
    .poll(() => studio(page, `s.engine === 'ready' && !!s.types['thermal.room']`), { timeout: 60_000 })
    .toBe(true)
  await expect
    .poll(() =>
      studio(
        page,
        `s.checkedRevision === s.revision && s.diagnostics.filter(d => d.severity === 'error').length`,
      ),
    )
    .toBe(0)
  expect((await run(page)).status).toBe('success')
  const T = await values(page, 'room.T')
  expect(T.last).toBeGreaterThan(19)
  expect(T.last).toBeLessThan(21)
  await page.getByLabel('Find a block').fill('thermostat')
  await expect(page.locator('[data-type="thermal.thermostat"]')).toBeVisible()
  execFileSync(
    'julia',
    ['--startup-file=no', '--project=server', '../bin/opendynamics.jl', 'plugin', 'remove', 'ThermalBlocks'],
    { env },
  )
})

test('C05, C07: linear analysis of the first loop', async ({ page }) => {
  await start(page)
  await example(page, 'labs/lab1-solution')
  await page.getByTestId('tab-analysis').click()
  await page.getByTestId('analyse').click()
  await expect(page.locator('.dock svg.chart').first()).toBeVisible({ timeout: 40_000 })
  await page.screenshot({ path: '../build/evidence/analysis.png' })
  await expect(page.locator('.dock')).toContainText(/Poles:\s*−3(?![.\d])/) // closed-loop pole at −(1+K)
})
