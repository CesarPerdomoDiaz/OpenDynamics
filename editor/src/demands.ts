// Checks as the editor sees them: what each kind is called, which numbers it needs, and a sentence for each.
import type { Doc, Json } from './types'
import { formatNumber, setParam } from './doc'

export interface Check {
  id: string
  kind: string
  signal?: string
  title?: string
  [k: string]: Json | undefined
}
export interface Experiment {
  checks: Check[]
  vary?: Record<string, { relative?: number; min?: number; max?: number }>
  samples?: number
  tunable?: Record<string, [number, number]>
  objective?: { minimize?: string; maximize?: string }
  [k: string]: unknown
}
export type Status = 'passed' | 'failed' | 'inconclusive' | 'invalid'
export interface Verdict {
  id: string
  kind: string
  status: Status
  message: string
  measured: number | null
  margin: number | null
  relativeMargin: number | null
  uncertainty: number | null
  at: number | null
  unit: string
  signal: string
  blocks: string[]
  events: { t: number; block: string; message: string }[]
  scenario?: string
  passedIn?: number
  of?: number
}
export interface Verification {
  status: Status | 'cancelled'
  summary: string
  checks: Verdict[]
  problems: { code: string; message: string; block: string }[]
  counterexample: {
    check: string
    scenario: string
    set: Record<string, Json>
    message: string
    at: number | null
  } | null
  scenarios: number
  evidence: string
}
export interface Change {
  kind: string
  key: string
  text: string
  cosmetic: boolean
  block?: string
  blocks?: string[]
  changes?: { change: string; message: string }[]
}
export interface Proposal {
  id: string
  author: string
  intent: string
  status: 'open' | 'accepted' | 'rejected'
  note: string
  changes: Change[]
  before: Verification | null
  after: Verification | null
  model: Doc
}

const F: Record<string, [string, string]> = {
  limit: ['Limit', 'u'],
  lower: ['At least', 'u'],
  upper: ['At most', 'u'],
  target: ['Target', 'u'],
  tolerance: ['Tolerance ±', 'u'],
}
export interface Kind {
  kind: string
  label: string
  group: string
  signal: boolean
  fields: [string, string, string][]
  start?: Record<string, Json>
}
const k = (
  group: string,
  kind: string,
  label: string,
  signal: boolean,
  ...fields: (string | [string, string, string])[]
): Kind => ({
  kind,
  label,
  group,
  signal,
  fields: fields.map((f) => (typeof f === 'string' ? [f, ...F[f]] : f)),
})
export const KINDS: Kind[] = [
  k('Limits', 'maximum', 'Never above', true, 'limit'),
  k('Limits', 'minimum', 'Never below', true, 'limit'),
  k('Limits', 'magnitude', 'Magnitude never above', true, 'limit'),
  k('Limits', 'between', 'Always between', true, 'lower', 'upper'),
  k('Limits', 'variation', 'Varies by at most', true, 'limit'),
  k('Limits', 'reach', 'Reaches at least once', true, 'limit'),
  k('Response', 'final', 'Final value', true, 'target', 'tolerance'),
  k('Response', 'settling', 'Settling time', true, 'target', 'tolerance', ['limit', 'Within', 's']),
  k('Response', 'overshoot', 'Overshoot', true, 'target', ['limit', 'At most', '%']),
  k('Response', 'rise', 'Rise time, 10 to 90 %', true, 'target', ['limit', 'At most', 's']),
  k('Averages', 'rms', 'RMS value', true, 'lower', 'upper'),
  k('Averages', 'mean', 'Average', true, 'lower', 'upper'),
  k('Averages', 'integral', 'Integral over time', true, 'lower', 'upper'),
  k('Stability', 'stable', 'Disturbances die out', false),
  k('Stability', 'phase_margin', 'Phase margin', true, ['limit', 'At least', '°']),
  k('Stability', 'gain_margin', 'Gain margin', true, ['limit', 'At least', 'dB']),
  k('Energy and events', 'energy', 'Energy quantity', false, 'lower', 'upper'),
  k('Energy and events', 'energy_balance', 'Energy balance closes', false),
  k('Energy and events', 'events', 'Number of events', false, ['limit', 'At most', '']),
]
export const kindOf = (c: Check) => KINDS.find((q) => q.kind === c.kind)
export const experimentOf = (doc: Doc): Experiment => {
  const e = doc.checks as Experiment | undefined
  return e && Array.isArray(e.checks) ? e : { checks: [] }
}
export const withExperiment = (doc: Doc, e: Experiment): Doc => {
  const { checks: _old, ...rest } = doc
  return e.checks.length || Object.keys(e).length > 1 ? ({ ...rest, checks: e } as Doc) : (rest as Doc)
}
export const checkKey = (doc: Doc) => JSON.stringify(experimentOf(doc))

/** What a check demands, in words. */
export function demand(c: Check, unit = ''): string {
  if (c.title) return c.title
  const n = (key: string, u = (c.unit as string) || unit) =>
    typeof c[key] === 'number'
      ? formatNumber(c[key] as number) + (u ? (u === '°' || u === '%' ? ' ' : ' ') + u : '')
      : '…'
  const s = c.signal || '…',
    range =
      typeof c.lower === 'number' && typeof c.upper === 'number'
        ? `between ${n('lower')} and ${n('upper')}`
        : typeof c.lower === 'number'
          ? `at least ${n('lower')}`
          : `at most ${typeof c.upper === 'number' ? n('upper') : n('limit')}`
  const w =
    typeof c.from === 'number' || typeof c.to === 'number'
      ? ` (${typeof c.from === 'number' ? `from ${formatNumber(c.from)} s` : ''}${typeof c.from === 'number' && typeof c.to === 'number' ? ' ' : ''}${typeof c.to === 'number' ? `to ${formatNumber(c.to)} s` : ''})`
      : ''
  return (
    (
      {
        maximum: `${s} never above ${n('limit')}`,
        minimum: `${s} never below ${n('limit')}`,
        magnitude: `|${s}| never above ${n('limit')}`,
        between: `${s} always ${range}`,
        variation: `${s} varies by at most ${n('limit')}`,
        reach: `${s} reaches ${n('limit')}`,
        final: `${s} ends at ${n('target')} ± ${n('tolerance')}`,
        settling: `${s} settles to ${n('target')} ± ${n('tolerance')} within ${n('limit', 's')}`,
        overshoot: `${s} overshoots ${n('target')} by at most ${n('limit', '%')}`,
        rise: `${s} rises to ${n('target')} within ${n('limit', 's')}`,
        rms: `RMS of ${s} ${range}`,
        mean: `Average of ${s} ${range}`,
        integral: `Integral of ${s} ${range}`,
        reference: `${s} follows a recorded trace within ${n('limit')}`,
        stable: 'Disturbances die out',
        phase_margin: `Phase margin at ${s} at least ${n('limit', '°')}`,
        gain_margin: `Gain margin at ${s} at least ${n('limit', 'dB')}`,
        energy: `Energy ${c.quantity ?? '…'} ${range}`,
        energy_balance: 'Energy balance closes',
        events: `At most ${n('limit', '')} events${c.match ? ` like “${c.match}”` : ''}`,
      } as Record<string, string>
    )[c.kind] + w
  )
}
/** A check that lacks a number or a signal cannot be judged yet. */
export const complete = (c: Check) => {
  const q = kindOf(c)
  return (
    !q ||
    ((!q.signal || !!c.signal) &&
      (['rms', 'mean', 'integral', 'energy'].includes(c.kind)
        ? ['lower', 'upper', 'limit'].some((f) => typeof c[f] === 'number')
        : q.fields.every(([f]) => typeof c[f] === 'number')) &&
      (c.kind !== 'energy' || !!c.quantity))
  )
}
/** The signals a check or formula speaks of. `known` holds every name the run knows, inside subsystems too. */
export function signalsIn(text: string, known: (name: string) => string | undefined): string[] {
  if (known(text)) return [known(text)!]
  const found = (text.match(/[\w-]+(?:\/[\w-]+)*\.\w+(?:\[\d+\])?/g) ?? []).map((t) => {
    for (let s = t; ;) {
      const n = known(s)
      if (n) return n
      const i = s.search(/[/-]/)
      if (i < 0) return undefined
      s = s.slice(i + 1)
    }
  })
  return [...new Set(found.filter((n): n is string => !!n))]
}
export function freshCheckId(e: Experiment, kind: string) {
  const used = new Set(e.checks.map((c) => c.id))
  if (!used.has(kind)) return kind
  let n = 2
  while (used.has(`${kind}_${n}`)) n++
  return `${kind}_${n}`
}
export const applySet = (doc: Doc, set: Record<string, Json>): Doc =>
  Object.entries(set).reduce((d, [key, v]) => {
    const i = key.lastIndexOf('.')
    return setParam(d, key.slice(0, i), key.slice(i + 1), v)
  }, doc)
