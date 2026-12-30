import { expect, test } from '@playwright/test'
import { rmSync } from 'node:fs'
import { example, home, setParam, start, studio, values } from './helpers'

test('checks: state demands, see one fail, find out why, tune, and test the checks themselves', async ({
  page,
}) => {
  rmSync(`${home}/checked motor.od.json`, { force: true })
  await start(page)
  await example(page, 'control/motor-speed')
  await page.getByTestId('tab-checks').click()
  // the example brings its own checks: they pass, and are then removed one by one
  await page.getByTestId('verify').click()
  await expect(page.getByTestId('verdict')).toHaveText('All checks pass')
  for (let n = await studio(page, 's.doc.checks.checks.length'); n > 0; n--)
    await page.getByRole('button', { name: 'Remove this check' }).click()
  expect(await studio(page, `'checks' in s.doc`)).toBe(false)
  await page.getByTestId('add-check').click()
  // the speed settles at 60 ± 1.2 rad/s; a current limit
  await page.getByTestId('check-kind').selectOption('settling')
  await page.getByTestId('check-signal').selectOption('motor.w')
  for (const [f, v] of [
    ['target', '60'],
    ['tolerance', '1.2'],
    ['limit', '3'],
    ['from', '0.5'],
    ['to', '5.9'],
  ]) {
    await page.getByTestId(`check-${f}`).fill(v)
    await page.getByTestId(`check-${f}`).press('Enter')
  }
  await page.getByTestId('add-check').click()
  await page.getByTestId('check-signal').selectOption('motor.i')
  await expect(page.getByTestId('verify')).toBeDisabled() // a limit is missing
  await page.getByTestId('check-limit').fill('11')
  await page.getByTestId('check-limit').press('Enter')
  await page.getByTestId('verify').click()
  await expect(page.getByTestId('verdict')).toBeVisible()
  const first = await studio(page, 's.verification.result')
  expect(first.checks.map((c: any) => c.id)).toEqual(['maximum', 'maximum_2'])
  expect(first.checks[1].status).toBe('passed')

  // the same demands with 30 % more or less inertia
  await page.getByText('Variations').click()
  await page.getByTestId('vary-add').focus()
  await expect(page.getByTestId('vary-add').locator('option', { hasText: 'motor.J' })).toHaveCount(1)
  await page.getByTestId('vary-add').selectOption('motor.J')
  await expect(page.getByText('Changed since the last check')).toBeVisible()
  await page.getByTestId('verify').click()
  await expect(page.getByTestId('verdict')).toBeVisible()
  const second = await studio(page, 's.verification.result')
  expect(second.scenarios).toBe(3)
  const bad = second.checks.find((c: any) => c.status === 'failed')
  expect(bad).toBeTruthy()
  await page.screenshot({ path: '../build/evidence/checks.png' })

  // the worst case can be looked at, and it is the run that broke the limit
  await page.getByTestId(`check-${bad.id}`).click()
  await page.getByTestId('show-case').click()
  await expect.poll(() => studio(page, `s.runs.some(r => r.label === 'Worst case')`)).toBe(true)
  const worst = await values(
    page,
    bad.signal,
    await studio(page, `s.runs.find(r => r.label === 'Worst case').runId`),
  )
  if (bad.kind === 'maximum') expect(Math.abs(worst.max - bad.measured)).toBeLessThan(0.02)
  await page.screenshot({ path: '../build/evidence/worst-case.png' })

  // search for values that pass everywhere, and use them
  await page.getByTestId('tab-explore').click()
  await page.getByTestId('explore-tune').click()
  for (const k of ['pi.Kp', 'pi.Ki', 'pi.b']) {
    await expect(page.getByTestId('tune-add').locator('option', { hasText: k })).toHaveCount(1)
    await page.getByTestId('tune-add').selectOption(k)
  }
  await page.getByTestId('tune-run').click()
  await expect(page.getByTestId('tuned')).toBeVisible({ timeout: 60_000 })
  await expect(page.getByTestId('tuned')).toHaveText('Found values that pass every check')
  await page.screenshot({ path: '../build/evidence/tune.png' })
  await page.getByTestId('tune-apply').click()
  await page.getByTestId('tab-checks').click()
  await page.getByTestId('verify').click()
  await expect(page.getByTestId('verdict')).toHaveText('All checks pass')
  await page.getByTestId('strength-run').click()
  await expect(page.getByTestId('strength')).toContainText('typical mistakes')
  await page.screenshot({ path: '../build/evidence/strength.png' })

  // checks travel with the file and survive undo
  await page.keyboard.press('Control+s')
  await page.getByTestId('save-name').fill('checked motor')
  await page.getByTestId('save-ok').click()
  await expect.poll(() => studio(page, 's.file?.path')).toBe('checked motor.od.json')
  const saved = await studio(page, 'JSON.stringify(s.doc.checks)')
  await page.reload()
  await expect.poll(() => studio(page, 's.engine')).toBe('ready')
  await page.evaluate(() =>
    (window as any).studio.state().open({ path: 'checked motor.od.json', source: 'home' }),
  )
  await expect.poll(() => studio(page, 's.doc.checks?.checks?.length')).toBe(2)
  expect(JSON.parse(await studio(page, 'JSON.stringify(s.doc.checks)'))).toEqual(JSON.parse(saved))
})

test('sweeps: one value as a curve, two as a map, and a click uses the values', async ({ page }) => {
  await start(page)
  await example(page, 'labs/lab1-solution')
  await page.evaluate(() => {
    const s = (window as any).studio.state()
    s.commit({
      ...s.doc,
      checks: {
        checks: [
          { id: 'end', kind: 'final', signal: 'plant.y', target: 0.8, tolerance: 0.05 },
          { id: 'fast', kind: 'settling', signal: 'plant.y', target: 0.8, tolerance: 0.06, limit: 1 },
        ],
      },
    })
  })
  await page.getByTestId('tab-explore').click()
  await expect(page.getByTestId('sweep-0').locator('option', { hasText: 'gain.K' })).toHaveCount(1)
  await page.getByTestId('sweep-0').selectOption('gain.K')
  await page.getByTestId('sweep-run').click()
  await expect(page.getByTestId('sweep-summary')).toContainText('of 13 combinations')
  await page.screenshot({ path: '../build/evidence/sweep-1.png' })
  await page.getByTestId('sweep-1').selectOption('plant.tau')
  await page.getByTestId('sweep-run').click()
  await expect(page.getByTestId('sweep-summary')).toContainText('of 169 combinations')
  await page.screenshot({ path: '../build/evidence/sweep-2.png' })
  await page.locator('.cell.passed').first().click()
  await page.getByTestId('tab-checks').click()
  await page.getByTestId('verify').click()
  await expect(page.getByTestId('verdict')).toHaveText('All checks pass')
  await setParam(page, 'gain', 'K', '1')
  await expect(page.getByText('Changed since the last check')).toBeVisible()
})

test('V12: how far one value can go, and what fails beyond', async ({ page }) => {
  await start(page)
  await example(page, 'labs/lab1-solution')
  // y(5) = K/(1 + K)·(1 − e^(−5(1 + K))): at most 0.8 up to K = 4, at least 0.5 from K = 1
  await page.evaluate(() => {
    const s = (window as any).studio.state()
    s.commit({
      ...s.doc,
      checks: {
        checks: [
          { id: 'top', kind: 'maximum', signal: 'plant.y', limit: 0.8 },
          { id: 'end', kind: 'final', signal: 'plant.y', target: 0.9, tolerance: 0.4 },
          { id: 'calm', kind: 'variation', signal: 'plant.y', limit: 0.01, from: 4 },
        ],
      },
    })
  })
  await page.getByTestId('tab-explore').click()
  await page.getByTestId('explore-limits').click()
  await expect(page.getByTestId('limits-of').locator('option', { hasText: 'gain.K' })).toHaveCount(1)
  await page.getByTestId('limits-of').selectOption('gain.K')
  await page.getByTestId('limits-lo').fill('0')
  await page.getByTestId('limits-lo').press('Enter')
  await page.getByTestId('limits-hi').fill('10')
  await page.getByTestId('limits-hi').press('Enter')
  await page.getByTestId('limits-run').click()
  await expect(page.getByTestId('limits-found')).toContainText('Every check passes from')
  const [lo, hi] = (await page.getByTestId('limits-found').textContent())!.match(/[\d.]+/g)!.map(Number)
  expect(Math.abs(lo - 1)).toBeLessThan(2e-3)
  expect(Math.abs(hi - 4)).toBeLessThan(2e-3)
  await expect(page.locator('.beyond li')).toHaveCount(2)
  await expect(page.locator('.beyond')).toContainText('no longer holds: plant.y never above 0.8')
  await page.screenshot({ path: '../build/evidence/limits.png' })
  await page.getByTestId('limits-lo').fill('6')
  await page.getByTestId('limits-lo').press('Enter')
  await page.getByTestId('limits-run').click()
  await expect(page.getByTestId('limits-found')).toHaveText('No value tried in this range passes every check')
})

test('V14: values from a measurement, and which single value has changed', async ({ page }) => {
  await start(page)
  await example(page, 'labs/lab1-solution')
  const K = await studio(page, 's.doc.blocks.gain.params.K')
  // the closed loop with a plant of τ = 0.6 s instead of 1 s, and repeatable noise of 0.004
  let seed = 7
  const noise = () => {
    let v = 0
    for (let i = 0; i < 12; i++) {
      seed = (seed * 16807) % 2147483647
      v += seed / 2147483647
    }
    return (v - 6) * 0.004
  }
  const rows = Array.from({ length: 201 }, (_, i) => {
    const t = i / 40
    return `${t},${(K / (1 + K)) * (1 - Math.exp((-(1 + K) * t) / 0.6)) + noise()},${i === 5 ? '' : 1}`
  })
  await page.getByTestId('tab-explore').click()
  await page.getByTestId('explore-fit').click()
  await page
    .getByTestId('fit-file')
    .setInputFiles({ name: 'bad.csv', mimeType: 'text/csv', buffer: Buffer.from('time,level\n1,2\n0,3') })
  await expect(page.getByText('The times must increase')).toBeVisible()
  await page
    .getByTestId('fit-file')
    .setInputFiles({
      name: 'tank.csv',
      mimeType: 'text/csv',
      buffer: Buffer.from(['time,level,inlet', ...rows].join('\n')),
    })
  await expect(page.getByText('tank.csv: 0 to 5 s')).toBeVisible()
  await expect(page.getByTestId('fit-run')).toBeDisabled()
  await page.getByTestId('fit-column-level').selectOption('plant.y')
  await expect(page.getByTestId('fit-add').locator('option', { hasText: 'plant.tau' })).toHaveCount(1)
  await page.getByTestId('fit-add').selectOption('plant.tau')
  await page.getByTestId('fit-add').selectOption('plant.K')
  await page.getByTestId('fit-noise-level').fill('0.004')
  await page.getByTestId('fit-noise-level').press('Enter')
  await page.getByTestId('fit-run').click()
  await expect(page.getByTestId('fitted')).toHaveText('With these values the model explains the data', {
    timeout: 60_000,
  })
  await expect(page.locator('.fit-chart path.after')).toHaveCount(1)
  await page.locator('.fit-chart').hover()
  await expect(page.locator('.explore figcaption')).toContainText('measured')
  await page.screenshot({ path: '../build/evidence/fit.png' })
  // one at a time: only the time constant explains it
  await page.getByTestId('fit-each').check()
  await page.getByTestId('fit-run').click()
  await expect(page.getByTestId('fitted')).toHaveText('One change explains the data: plant.tau', {
    timeout: 60_000,
  })
  await page.screenshot({ path: '../build/evidence/fit-each.png' })
  // the setting survives a look at another tab
  await page.getByTestId('tab-checks').click()
  await page.getByTestId('tab-explore').click()
  await page.getByTestId('explore-fit').click()
  await expect(page.getByTestId('fitted')).toBeVisible()
  await page.getByTestId('fit-apply').click()
  expect(Math.abs((await studio(page, 's.doc.blocks.plant.params.tau')) - 0.6)).toBeLessThan(0.01)
  await expect(page.getByText('The model has changed since this fit')).toBeVisible()
})

test('V10: formulas of signals inside subsystems, written by choosing', async ({ page }) => {
  await start(page)
  await example(page, 'labs/lab1-solution')
  // put gain and plant into a subsystem; its output has a name of its own
  await page.evaluate(() => {
    const s = (window as any).studio.state()
    s.set({ selected: ['gain', 'plant'] })
    s.group()
  })
  await expect.poll(() => studio(page, 's.checkedRevision === s.revision')).toBe(true)
  const sub = await studio(
      page,
      `Object.keys(s.doc.blocks).find(k => s.doc.blocks[k].type === 'core.subsystem')`,
    ),
    out = await studio(page, `s.terminals['${sub}'].outputs[0].name`)
  await page.getByTestId('tab-checks').click()
  if (await studio(page, '!!s.doc.checks'))
    for (let n = await studio(page, 's.doc.checks.checks.length'); n > 0; n--)
      await page.getByRole('button', { name: 'Remove this check' }).click()
  await page.getByTestId('add-check').click()
  await page.getByTestId('check-signal').selectOption(`${sub}.${out}`)
  await page.getByTestId('check-limit').fill('0.7')
  await page.getByTestId('check-limit').press('Enter')
  await page.getByTestId('add-check').click()
  await page.getByTestId('check-kind').selectOption('variation')
  await page.getByTestId('check-signal').selectOption('=')
  await page.getByTestId('formula-add').selectOption('ref.y')
  await page.getByTestId('formula-add').selectOption(`${sub}/plant.y`)
  await expect(page.getByTestId('check-formula')).toHaveValue(`ref.y - ${sub}/plant.y`)
  await page.getByTestId('check-limit').fill('0.01')
  await page.getByTestId('check-limit').press('Enter')
  await page.getByTestId('check-from').fill('3')
  await page.getByTestId('check-from').press('Enter')
  await page.getByTestId('verify').click()
  await expect(page.getByTestId('verdict')).toHaveText('All checks pass')
  await page.screenshot({ path: '../build/evidence/formula.png' })
  await page.getByTestId('show-case').click()
  await expect.poll(() => studio(page, 's.picked')).toEqual(['ref.y', `${sub}/plant.y`])
})
