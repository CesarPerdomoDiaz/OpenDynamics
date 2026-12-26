import { describe, expect, it } from 'vitest'
import { addBlock, connect, connectionProblem, copyItems, emptyDoc, formatNumber, graphAt, groupItems, mathKey, moveBlocks, parseMatrix, parseVector, pasteItems, removeItems, setParam } from './doc'
import { divergence, route, shapeOf } from './route'
import type { BlockType, Doc, PortDef, Terminals } from './types'

const p = (name: string, kind: PortDef['kind'] = 'signal'): PortDef => ({ name, label: name, kind, width: 1, unit: '', probe: false, optional: false, doc: '' })
const def = (type: string, i: string[], o: string[]): BlockType => ({ type, version: 1, title: type, category: '', doc: '', shape: 'rect', symbol: '', role: 'block', origin: '', params: [], inputs: i.map((n) => p(n)), outputs: o.map((n) => p(n)) })
const gain = def('t.gain', ['u'], ['y']), src = def('t.src', [], ['y'])
const termOf = (d: Doc): Record<string, Terminals> => Object.fromEntries(Object.entries(d.blocks).map(([k, b]) => [k, b.type === 't.src' ? src : gain]))
const chain = () => {
  let d = emptyDoc()
  ;[d] = addBlock(d, '', src, 0, 0)
  for (let i = 0; i < 3; i++) [d] = addBlock(d, '', gain, 100 * (i + 1), 0)
  const t = termOf(d)
  d = connect(d, '', t, { block: 'src1', port: 'y' }, { block: 'gain1', port: 'u' })
  d = connect(d, '', t, { block: 'gain1', port: 'y' }, { block: 'gain2', port: 'u' })
  return connect(d, '', t, { block: 'gain3', port: 'u' }, { block: 'gain2', port: 'y' }) // drawn backwards
}
describe('document editing', () => {
  it('orients wires from output to input', () => {
    expect(Object.values(chain().wires).at(-1)).toEqual({ from: { block: 'gain2', port: 'y' }, to: { block: 'gain3', port: 'u' } })
  })
  it('replaces the driver of an input and never leaves two', () => {
    let d = chain()
    d = connect(d, '', termOf(d), { block: 'src1', port: 'y' }, { block: 'gain3', port: 'u' })
    const into = Object.values(d.wires).filter((w) => w.to.block === 'gain3')
    expect(into).toHaveLength(1)
    expect(into[0].from.block).toBe('src1')
  })
  it('refuses input to input and mixed kinds', () => {
    const d = chain(), t = termOf(d)
    expect(connectionProblem(d, t, '', { block: 'gain1', port: 'u' }, { block: 'gain2', port: 'u' })).toMatch(/inputs/)
    const t2 = { ...t, gain2: { inputs: [p('u', 'power')], outputs: [] } }
    expect(connectionProblem(d, t2, '', { block: 'src1', port: 'y' }, { block: 'gain2', port: 'u' })).toMatch(/cannot join/)
  })
  it('removes wires with their blocks and keeps the input document intact', () => {
    const d = chain(), before = JSON.stringify(d)
    const r = removeItems(d, '', ['gain2'], [])
    expect(Object.keys(r.wires)).toHaveLength(1)
    expect(r.layout.gain2).toBeUndefined()
    expect(JSON.stringify(d)).toBe(before)
  })
  it('pastes with new ids and internal wires', () => {
    const d = chain()
    const [r, ids] = pasteItems(d, '', copyItems(d, '', ['gain1', 'gain2']))
    expect(ids).toEqual(['gain4', 'gain5'])
    expect(Object.values(r.wires).some((w) => w.from.block === 'gain4' && w.to.block === 'gain5')).toBe(true)
  })
  it('ignores layout and names in the math key', () => {
    const d = chain()
    expect(mathKey(moveBlocks(d, '', { gain1: { x: 5, y: 5 } }))).toBe(mathKey(d))
    expect(mathKey(setParam(d, 'gain1', 'K', 3))).not.toBe(mathKey(d))
  })
  it('groups blocks into a subsystem with one port per crossing driver', () => {
    const d = chain()
    const [r, sid] = groupItems(d, '', ['gain1', 'gain2'], termOf(d))!
    const g = graphAt(r, sid)
    expect(Object.values(g.blocks).map((b) => b.type).sort()).toEqual(['core.inport', 'core.outport', 't.gain', 't.gain'])
    expect(Object.keys(g.wires)).toHaveLength(3)
    expect(Object.values(r.wires)).toHaveLength(2)
    expect(r.layout[`${sid}/gain1`]).toBeDefined()
  })
  it('reads vectors, matrices and formats numbers', () => {
    expect(parseVector('[1, 2 3]')).toEqual([1, 2, 3])
    expect(parseMatrix('[0 1; -1 -2]')).toEqual([[0, 1], [-1, -2]])
    expect(parseMatrix('1 2; 3')).toBeNull()
    expect(parseVector('a')).toBeNull()
    expect(formatNumber(0.63347528)).toBe('0.63348')
    expect(formatNumber(-1234567)).toBe('−1.235e6')
  })
})
describe('routing', () => {
  const box = { x: 0, y: 0, w: 60, h: 60 }
  it('draws straight wires between aligned terminals', () => expect(route({ x: 60, y: 30, side: 'right' }, { x: 200, y: 30, side: 'left' }, [box])).toHaveLength(2))
  it('stays orthogonal and passes feedback under the blocks', () => {
    const r = route({ x: 300, y: 30, side: 'right' }, { x: 0, y: 30, side: 'left' }, [box, { x: 240, y: 0, w: 60, h: 60 }])
    r.slice(1).forEach((q, i) => expect(q.x === r[i].x || q.y === r[i].y).toBe(true))
    expect(Math.max(...r.map((q) => q.y))).toBeGreaterThanOrEqual(90)
  })
  it('marks where branches separate', () => {
    const a = route({ x: 0, y: 0, side: 'right' }, { x: 200, y: 0, side: 'left' }, []), b = route({ x: 0, y: 0, side: 'right' }, { x: 200, y: 80, side: 'left' }, [])
    expect(divergence(a, b)).toEqual({ x: 100, y: 0 })
  })
  it('puts terminals on the grid', () => {
    for (const n of [1, 2, 3, 4, 5]) {
      const s = shapeOf('rect', 'block', { inputs: Array.from({ length: n }, (_, i) => p('u' + i)), outputs: [p('y')] })
      Object.values(s.spots).forEach((q) => { expect(q.y % 10).toBe(0); expect(q.y).toBeGreaterThan(0); expect(q.y).toBeLessThan(s.h) })
    }
  })
})
