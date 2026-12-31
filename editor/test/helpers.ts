import { expect, type Page } from '@playwright/test'

export const home = `../build/${process.env.OD_PART ?? 'e2e'}-home`
export const studio = (page: Page, expr: string) =>
  page.evaluate(`(() => { const s = window.studio.state(); return ${expr} })()`) as Promise<any>
export async function start(page: Page, keep = false) {
  await page.goto('/#token=testtoken')
  // clear while the editor is not loaded, so that its autosave cannot write in between
  if (!keep) {
    await page.goto('/icon.svg')
    await page.evaluate(() => localStorage.clear())
    await page.goto('/#token=testtoken')
  }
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
export const port = (page: Page, block: string, name: string) =>
  page.locator(`[data-testid="block-${block}"] .react-flow__handle[data-handleid="${name}"]`)
export async function wire(page: Page, a: [string, string], b: [string, string]) {
  const p = (await port(page, ...a).boundingBox())!,
    q = (await port(page, ...b).boundingBox())!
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
  const before = await studio(page, 's.current'),
    old: number[] = await studio(page, 's.toasts.map(t => t.id)')
  await page.getByTestId('run').click()
  // the first run of a model compiles it, which takes long on a busy computer
  await expect
    .poll(
      async () => {
        const r = await studio(
          page,
          '({ busy: !!s.running, current: s.current, errors: s.toasts.filter(t => t.tone === "error") })',
        )
        const fresh = r.errors.filter((t: any) => !old.includes(t.id))
        if (!r.busy && fresh.length)
          throw new Error(`the run was refused: ${fresh.map((t: any) => t.text).join(' | ')}`)
        return !r.busy && r.current !== before
      },
      { timeout: 60_000 },
    )
    .toBe(true)
  return studio(
    page,
    '(({ runId, status, message, meta }) => ({ runId, status, message, meta }))(s.runs.find(r => r.runId === s.current))',
  )
}
export async function menu(page: Page, name: string, item: string) {
  await page.getByRole('button', { name, exact: true }).click()
  await page.getByText(item, { exact: true }).click()
}
export async function example(page: Page, path: string) {
  await menu(page, 'File', 'Examples…')
  await page.getByTestId(`file-${path}.od.json`).click()
  await expect
    .poll(() =>
      studio(
        page,
        's.checkedRevision === s.revision && Object.keys(s.doc.blocks).length > 0 && s.dialog === null',
      ),
    )
    .toBe(true)
}
/** Every wire is drawn, no signal wire passes under a block, and the whole diagram is in view. */
export const diagramFaults = (page: Page) =>
  page.evaluate(() => {
    const s = (window as any).studio.state(),
      g = s.doc,
      bad: string[] = [],
      pane = document.querySelector('[data-testid=canvas]')!.getBoundingClientRect()
    const boxes = [...document.querySelectorAll('.react-flow__node')].map(
      (n) => [n.getAttribute('data-id')!, n.getBoundingClientRect()] as const,
    )
    for (const [id, r] of boxes)
      if (r.left < pane.left || r.right > pane.right || r.top < pane.top || r.bottom > pane.bottom)
        bad.push(`${id} is outside the view`)
    for (const [id, w] of Object.entries<any>(g.wires)) {
      const path = document.querySelector(
        `[data-wire="${CSS.escape(id)}"] .wire-line`,
      ) as SVGPathElement | null
      if (!path || path.getTotalLength() < 1) {
        bad.push(`${id} is not drawn`)
        continue
      }
      if (!path.closest('.signal')) continue
      const m = path.getScreenCTM()!,
        L = path.getTotalLength()
      for (let k = 0; k <= L; k += 4) {
        const q = path.getPointAtLength(k).matrixTransform(m),
          hit = boxes.find(
            ([, r]) => q.x > r.left + 4 && q.x < r.right - 4 && q.y > r.top + 4 && q.y < r.bottom - 4,
          )
        if (hit) {
          bad.push(`${id} passes under ${hit[0]}`)
          break
        }
      }
    }
    return bad
  })
/** Largest absolute and last value of a signal, read from the engine's own record. */
export const values = (page: Page, sig: string, runId?: string) =>
  page.evaluate(
    async ([sig, runId]) => {
      const s = (window as any).studio.state(),
        id = runId ?? s.current
      const r = await (window as any).studio.call('trace', { runId: id, signals: [sig], points: 1e7 })
      const v: number[] = r.v[0]
      return {
        t: r.t as number[],
        v,
        min: v.reduce((a, b) => Math.min(a, b)),
        max: v.reduce((a, b) => Math.max(a, b)),
        last: v.at(-1)!,
      }
    },
    [sig, runId] as const,
  )
