import { readdirSync, readFileSync } from 'node:fs'
import Ajv2020 from 'ajv/dist/2020'
import { describe, expect, it } from 'vitest'
import { emptyDoc } from './doc'
import {
  applySet,
  checkKey,
  complete,
  demand,
  experimentOf,
  freshCheckId,
  KINDS,
  signalsIn,
  withExperiment,
} from './demands'

const valid = new Ajv2020({ strict: false }).compile(
  JSON.parse(readFileSync('../docs/schema/experiment.schema.json', 'utf8')),
)
describe('checks in the editor', () => {
  it('knows the same kinds as the engine', () => {
    const engine = JSON.parse(
      readFileSync('../docs/schema/experiment.schema.json', 'utf8'),
    ).properties.checks.items.oneOf.map((q: any) => q.title)
    expect([...KINDS.map((k) => k.kind), 'reference'].sort()).toEqual([...engine].sort()) // a recorded trace is given in the file
  })
  it('writes every kind as a sentence and in the published format', () => {
    for (const k of KINDS) {
      const c = {
        id: k.kind,
        kind: k.kind,
        ...(k.signal ? { signal: 'a.y' } : {}),
        ...(k.kind === 'energy' ? { quantity: 'loss' } : {}),
        ...Object.fromEntries(k.fields.map(([f], i) => [f, i + 1])),
      }
      expect(complete(c), k.kind).toBe(true)
      expect(demand(c), k.kind).not.toMatch(/undefined|…/)
      expect(valid({ checks: [c] }), k.kind + JSON.stringify(valid.errors)).toBe(true)
    }
    expect(complete({ id: 'x', kind: 'maximum', signal: 'a.y' })).toBe(false)
    expect(complete({ id: 'x', kind: 'rms', signal: 'a.y', upper: 3 })).toBe(true)
    expect(valid({ checks: [{ kind: 'maximum', signal: 'a.y', limitt: 1 }] })).toBe(false)
  })
  it('accepts the checks of every example', () => {
    let n = 0
    for (const f of readdirSync('../examples', { recursive: true, encoding: 'utf8' }).filter((q) =>
      q.endsWith('.od.json'),
    )) {
      const d = JSON.parse(readFileSync(`../examples/${f}`, 'utf8'))
      if (d.checks) {
        n++
        expect(valid(d.checks), f + JSON.stringify(valid.errors)).toBe(true)
      }
    }
    expect(n).toBeGreaterThan(6)
  })
  it('finds the signals in a formula, inside subsystems too', () => {
    const own = ['drive2/to_v.y', 'to_v.y', 'line.y', 'span1/tension.y', 'x-1.y', 'mux.y[2]'],
      alias: Record<string, string> = { 'span1.T': 'span1/tension.y' }
    const of = (t: string) => signalsIn(t, (n) => (own.includes(n) ? n : alias[n]))
    expect(of('drive2/to_v.y - line.y')).toEqual(['drive2/to_v.y', 'line.y'])
    expect(of('span1.T')).toEqual(['span1/tension.y'])
    expect(of('abs(span1.T/line.y)')).toEqual(['span1/tension.y', 'line.y'])
    expect(of('k/line.y + 3-to_v.y')).toEqual(['line.y', 'to_v.y'])
    expect(of('x-1.y*mux.y[2]')).toEqual(['x-1.y', 'mux.y[2]'])
    expect(of('nothing.here')).toEqual([])
  })
  it('stores checks in the model and leaves none behind', () => {
    const d = emptyDoc(),
      e = { checks: [{ id: 'maximum', kind: 'maximum', signal: 'a.y', limit: 1 }] },
      q = withExperiment(d, e)
    expect(experimentOf(q)).toEqual(e)
    expect(checkKey(q)).not.toBe(checkKey(d))
    expect(freshCheckId(e, 'maximum')).toBe('maximum_2')
    expect('checks' in withExperiment(q, { checks: [] })).toBe(false)
    const m = {
      ...d,
      blocks: {
        s: {
          type: 'core.subsystem',
          version: 1,
          name: 's',
          graph: {
            blocks: { g: { type: 'control.gain', version: 1, name: 'g', params: { K: 1 } } },
            wires: {},
          },
        },
      },
    }
    expect(applySet(m, { 's/g.K': 3 }).blocks.s.graph!.blocks.g.params!.K).toBe(3)
  })
})
