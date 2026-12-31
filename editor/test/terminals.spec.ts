import { mkdirSync } from 'node:fs'
import { expect, test } from '@playwright/test'
import { start, studio } from './helpers'

// A picture of all of them is in build/evidence/terminals.png.
test('every block with terminals has room for its pins and their labels', async ({ page }) => {
  await page.setViewportSize({ width: 2000, height: 2000 })
  await start(page)
  const count = await page.evaluate(() => {
    const s = (window as any).studio.state()
    const parts = s.catalog.filter((b: any) => b.type.startsWith('library.') && b.role === 'part')
    const columns = Math.ceil(Math.sqrt(parts.length * 1.05))
    s.commit({
      ...s.doc,
      blocks: Object.fromEntries(
        parts.map((b: any, i: number) => [
          `b${i}`,
          { type: b.type, version: b.version, name: b.title, params: {} },
        ]),
      ),
      wires: {},
      layout: Object.fromEntries(
        parts.map((_: any, i: number) => [
          `b${i}`,
          { x: 190 * (i % columns), y: 180 * Math.floor(i / columns) },
        ]),
      ),
    })
    return parts.length
  })
  expect(count).toBeGreaterThan(50)
  // with more than 150 blocks only those in view are drawn, so all have to be in view first
  await page.locator('.react-flow__controls-fitview').click()
  await expect(page.locator('.blk')).toHaveCount(count)
  await page.waitForTimeout(500)
  mkdirSync('../build/evidence', { recursive: true })
  await page.getByTestId('canvas').screenshot({ path: '../build/evidence/terminals.png' })
  const crowded = await page.evaluate(() => {
    const found: string[] = []
    const hit = (a: DOMRect, b: DOMRect) =>
      Math.min(a.right, b.right) - Math.max(a.left, b.left) > 1 &&
      Math.min(a.bottom, b.bottom) - Math.max(a.top, b.top) > 1
    for (const blk of document.querySelectorAll('.blk')) {
      const name = blk.querySelector('.blk-name')!.textContent
      const labels = [...blk.querySelectorAll('.port-label')]
      const box = (e: Element) => {
        const r = document.createRange()
        r.selectNodeContents(e)
        return r.getBoundingClientRect()
      }
      const things = [
        ...labels.map((e) => [e.textContent, box(e)] as const),
        ...[...blk.querySelectorAll('.sym')].map((e) => ['the drawing', e.getBoundingClientRect()] as const),
      ]
      things.forEach(([a, p], i) =>
        things.slice(i + 1).forEach(([b, q]) => hit(p, q) && found.push(`${name}: ${a} and ${b}`)),
      )
    }
    return found
  })
  expect(crowded).toEqual([])
  expect(await studio(page, 's.toasts.filter(t => t.tone === "error").length')).toBe(0)
})
