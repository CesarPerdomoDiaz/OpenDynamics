import { expect, test } from '@playwright/test'
import { drop, start, studio, wire } from './helpers'

test('a wire survives the diagram being redrawn at any moment of the drag', async ({ page }) => {
  await start(page)
  const a = await drop(page, 'control.step', 200, 160),
    b = await drop(page, 'control.gain', 420, 160)
  await expect.poll(() => studio(page, `!!s.terminals["${b}"]`)).toBe(true)
  // An engine reply replaces every node. Sweep that moment across press and release, counting event-loop turns.
  const lost = await page.evaluate(
    async ([a, b]) => {
      const studio = (window as any).studio
      const el = (k: string, p: string) =>
        document.querySelector(`[data-testid="block-${k}"] .react-flow__handle[data-handleid="${p}"]`)!
      const mid = (e: Element) => {
        const r = e.getBoundingClientRect()
        return { clientX: r.x + r.width / 2, clientY: r.y + r.height / 2 }
      }
      const fire = (e: Element | Document, t: string, at: object) => {
        e.dispatchEvent(
          new PointerEvent('pointer' + t, {
            bubbles: true,
            cancelable: true,
            isPrimary: true,
            pointerId: 1,
            button: 0,
            buttons: t === 'up' ? 0 : 1,
            ...at,
          }),
        )
        e.dispatchEvent(
          new MouseEvent('mouse' + t, {
            bubbles: true,
            cancelable: true,
            button: 0,
            buttons: t === 'up' ? 0 : 1,
            ...at,
          }),
        )
      }
      const turn = () =>
        new Promise<void>((r) => {
          const c = new MessageChannel()
          c.port1.onmessage = () => r()
          c.port2.postMessage(0)
        })
      const redraw = () => {
        const s = studio.state()
        s.set({ terminals: JSON.parse(JSON.stringify(s.terminals)) })
      }
      const frame = () => new Promise((r) => requestAnimationFrame(() => setTimeout(r, 0)))
      const lost: string[] = []
      for (const when of ['press', 'release'])
        for (let turns = 0; turns < 8; turns++) {
          studio.state().set({ doc: { ...studio.state().doc, wires: {} } })
          await frame()
          await frame()
          const from = el(a, 'y'),
            to = el(b, 'u'),
            p = mid(from),
            q = mid(to)
          if (when === 'press') {
            redraw()
            for (let i = 0; i < turns; i++) await turn()
          }
          fire(from, 'down', p)
          fire(document, 'move', { clientX: p.clientX + 30, clientY: p.clientY })
          await frame()
          if (when === 'release') {
            redraw()
            for (let i = 0; i < turns; i++) await turn()
          }
          fire(to, 'move', q)
          fire(to, 'up', q)
          await frame()
          if (Object.keys(studio.state().doc.wires).length !== 1) lost.push(`${when}+${turns}`)
        }
      return lost
    },
    [a, b],
  )
  expect(lost).toEqual([])
})

test('fast wiring without pauses keeps every connection', async ({ page }) => {
  for (let k = 0; k < 6; k++) {
    await start(page)
    const r = await drop(page, 'control.step', 120, 160),
      e = await drop(page, 'control.sum', 260, 160),
      g = await drop(page, 'control.gain', 400, 160)
    const p = await drop(page, 'control.first_order', 560, 160),
      s = await drop(page, 'control.scope', 760, 160)
    await wire(page, [r, 'y'], [e, 'u1'])
    await wire(page, [e, 'y'], [g, 'u'])
    await wire(page, [g, 'y'], [p, 'u'])
    await wire(page, [p, 'y'], [s, 'u1'])
    await wire(page, [p, 'y'], [e, 'u2'])
    expect(await studio(page, 'Object.keys(s.doc.wires).length')).toBe(5)
  }
})
