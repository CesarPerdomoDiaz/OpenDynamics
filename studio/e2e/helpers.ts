import { expect, type Page } from '@playwright/test'

export const studio = (page: Page, expr: string) => page.evaluate(`(() => { const s = window.studio.state(); return ${expr} })()`) as Promise<any>
export async function start(page: Page, keep = false) {
  await page.goto('/#token=testtoken')
  // clear while the editor is not loaded, so that its autosave cannot write in between
  if (!keep) { await page.goto('/icon.svg'); await page.evaluate(() => localStorage.clear()); await page.goto('/#token=testtoken') }
  await expect.poll(() => studio(page, 's.catalog.length'), { timeout: 60_000 }).toBeGreaterThan(20)
}
/** Drag a palette entry to a point of the canvas, given in screen pixels from its corner. */
export async function drop(page: Page, type: string, x: number, y: number) {
  const search = page.getByLabel('Find a block')
  await search.fill(type.split('.')[1].replaceAll('_', ' '))
  const before = await studio(page, 'Object.keys(s.doc.blocks)')
  await page.locator(`[data-type="${type}"]`).dragTo(page.getByTestId('canvas'), { targetPosition: { x, y } })
  await search.fill('')
  const after: string[] = await studio(page, 'Object.keys(s.doc.blocks)')
  return after.find((k) => !before.includes(k))!
}
export const port = (page: Page, block: string, name: string) => page.locator(`[data-testid="block-${block}"] .react-flow__handle[data-handleid="${name}"]`)
export async function wire(page: Page, a: [string, string], b: [string, string]) {
  const p = (await port(page, ...a).boundingBox())!, q = (await port(page, ...b).boundingBox())!
  await page.mouse.move(p.x + p.width / 2, p.y + p.height / 2)
  await page.mouse.down()
  await page.mouse.move((p.x + q.x) / 2, (p.y + q.y) / 2, { steps: 4 })
  await page.mouse.move(q.x + q.width / 2, q.y + q.height / 2, { steps: 4 })
  await page.mouse.up()
}
export async function setParam(page: Page, block: string, name: string, value: string) {
  await page.getByTestId(`block-${block}`).click()
  const f = page.getByTestId(`param-${name}`)
  await f.fill(value)
  await f.press('Enter')
}
export async function run(page: Page) {
  const before = await studio(page, 's.current')
  await page.getByTestId('run').click()
  await expect.poll(async () => (await studio(page, 's.running')) === null && (await studio(page, 's.current')) !== before).toBe(true)
  return studio(page, '(({ runId, status, message, meta }) => ({ runId, status, message, meta }))(s.runs.find(r => r.runId === s.current))')
}
