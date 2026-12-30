// What the panels that search for values share: the numbers of the model that can be varied, and using a value found.
import { useEffect, useMemo, useState } from 'react'
import { engine } from './api'
import { formatNumber, mathKey } from './doc'
import { applySet } from './demands'
import { useStore } from './store'

export type Scalar = { name: string; value: number }
export function useScalars() {
  const doc = useStore((s) => s.doc),
    file = useStore((s) => s.file),
    ready = useStore((s) => s.engine === 'ready'),
    key = useMemo(() => mathKey(doc), [doc]),
    [list, setList] = useState<Scalar[]>([])
  useEffect(() => {
    if (!ready) return
    let on = true
    engine
      .call<Scalar[]>('scalars', { model: doc, file })
      .then((r) => on && setList(r))
      .catch(() => {})
    return () => {
      on = false
    }
  }, [key, ready])
  return list
}
export const apply = (set: Record<string, number>, digits = 4) => {
  const s = useStore.getState()
  s.commit(
    applySet(s.doc, Object.fromEntries(Object.entries(set).map(([k, v]) => [k, +v.toPrecision(digits)]))),
  )
  s.toast(
    `Set ${Object.entries(set)
      .map(([k, v]) => `${k} = ${formatNumber(v, digits)}`)
      .join(', ')}. Undo with Ctrl Z.`,
  )
}
export const ticks = (a: number, b: number) => {
  const s = 10 ** Math.floor(Math.log10((b - a) / 4 || 1)),
    step = [1, 2, 5, 10].map((q) => q * s).find((q) => (b - a) / q <= 5) ?? s
  const out = []
  for (let t = Math.ceil(a / step) * step; t <= b + 1e-12; t += step) out.push(+t.toPrecision(10))
  return out
}
/** A range around the present value: a fifth to five times it. */
export const around = (v: number, f = 5): [number, number] =>
  v > 0
    ? [+(v / f).toPrecision(3), +(v * f).toPrecision(3)]
    : v < 0
      ? [+(v * f).toPrecision(3), +(v / f).toPrecision(3)]
      : [0, 1]
