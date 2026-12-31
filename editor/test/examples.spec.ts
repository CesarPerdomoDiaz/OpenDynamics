import { expect, test } from '@playwright/test'
import { readdirSync } from 'node:fs'
import { diagramFaults, start, studio } from './helpers'

test('every example opens complete: all terminals, all wires drawn, everything in view, ready to run', async ({
  page,
}) => {
  await start(page)
  await expect.poll(() => studio(page, 's.engine'), { timeout: 60_000 }).toBe('ready')
  const files = readdirSync('../examples', { recursive: true, encoding: 'utf8' })
    .filter((f) => f.endsWith('.od.json'))
    .map((f) => f.replaceAll('\\', '/'))
  expect(files.length).toBeGreaterThanOrEqual(20)
  test.setTimeout(60_000 + 4_000 * files.length) // the list grows, and each example still has its own limit below
  const faults: Record<string, string[]> = {}
  for (const f of files) {
    await page.evaluate((p) => (window as any).studio.state().open({ path: p, source: 'example' }), f)
    await expect.poll(() => studio(page, 's.checkedRevision === s.revision'), { timeout: 30_000 }).toBe(true)
    await page.waitForTimeout(150)
    const bad = await diagramFaults(page)
    // each wire ends at a terminal that is on the screen
    bad.push(
      ...(await page.evaluate(() => {
        const s = (window as any).studio.state()
        return Object.entries<any>(s.doc.wires).flatMap(([id, w]) =>
          [w.from, w.to]
            .filter(
              (e) =>
                !document.querySelector(
                  `.react-flow__node[data-id="${e.block}"] .react-flow__handle[data-handleid="${e.port}"]`,
                ),
            )
            .map((e) => `${id}: no terminal ${e.block}.${e.port}`),
        )
      })),
    )
    if (!f.includes('starter') || f.includes('lab2'))
      bad.push(
        ...(await studio(page, `s.diagnostics.filter(d => d.severity === 'error').map(d => d.message)`)),
      )
    if (bad.length) faults[f] = bad
  }
  expect(faults).toEqual({})
})
