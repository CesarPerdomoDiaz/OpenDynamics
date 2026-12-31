// Pure editing operations on a model document. Everything returns new objects and leaves the input
// untouched, so undo is a list of earlier documents.
import type { Block, BlockType, Doc, End, Graph, Json, Kind, PortDef, Terminals, Wire } from './types'

export const emptyDoc = (): Doc => ({
  format: 'opendynamics-model',
  formatVersion: 2,
  id: 'model-' + Math.random().toString(36).slice(2, 8),
  name: 'Untitled',
  description: '',
  blocks: {},
  wires: {},
  layout: {},
  experiment: {
    tStart: 0,
    tStop: 10,
    solver: 'auto',
    reltol: 1e-8,
    abstol: 1e-10,
    outputInterval: 0.01,
    seed: 1,
    mode: 'dynamic',
  },
})

export const join = (a: string, b: string) => (a ? a + '/' + b : b)
/** The first sentence of a help text. */
export const firstSentence = (s: string) => /^.*?[.!?:](?=\s|$)/.exec(s)?.[0].replace(/:$/, '.') ?? s
export const parentOf = (p: string) => (p.includes('/') ? p.slice(0, p.lastIndexOf('/')) : '')
export const leafOf = (p: string) => p.slice(p.lastIndexOf('/') + 1)

export function graphAt(doc: Doc, path: string): Graph {
  let g: Graph = doc
  for (const id of path ? path.split('/') : []) {
    const inner = g.blocks[id]?.graph
    if (!inner) return doc
    g = inner
  }
  return g
}
export function blockAt(doc: Doc, path: string): Block | undefined {
  return graphAt(doc, parentOf(path)).blocks[leafOf(path)]
}

function withGraph(doc: Doc, path: string, f: (g: Graph) => Graph): Doc {
  const go = (g: Graph, ids: string[]): Graph => {
    if (!ids.length) {
      const n = f(g)
      return { ...g, blocks: n.blocks, wires: n.wires }
    }
    const b = g.blocks[ids[0]]
    return { ...g, blocks: { ...g.blocks, [ids[0]]: { ...b, graph: go(b.graph!, ids.slice(1)) } } }
  }
  return go(doc, path ? path.split('/') : []) as Doc
}

export function freshId(g: Graph, type: string) {
  const base = type.slice(type.lastIndexOf('.') + 1).replace(/[^a-z0-9]/gi, '_')
  let n = 1
  while (g.blocks[base + n]) n++
  return base + n
}
function freshName(g: Graph, title: string) {
  const used = new Set(Object.values(g.blocks).map((b) => b.name))
  if (!used.has(title)) return title
  let n = 2
  while (used.has(`${title} ${n}`)) n++
  return `${title} ${n}`
}

export function addBlock(
  doc: Doc,
  path: string,
  def: BlockType,
  x: number,
  y: number,
  params?: Record<string, Json>,
): [Doc, string] {
  const g = graphAt(doc, path)
  const id = freshId(g, def.type)
  const b: Block = { type: def.type, version: def.version, name: freshName(g, def.title) }
  if (params) b.params = params
  if (def.role === 'subsystem') b.graph = { blocks: {}, wires: {} }
  if (def.role === 'inport' || def.role === 'outport')
    b.params = { label: def.role === 'inport' ? 'in' : 'out', kind: 'signal', ...params }
  const d = withGraph(doc, path, (q) => ({ ...q, blocks: { ...q.blocks, [id]: b } }))
  return [{ ...d, layout: { ...d.layout, [join(path, id)]: { x, y } } }, id]
}

export function removeItems(doc: Doc, path: string, blocks: string[], wires: string[]): Doc {
  const gone = new Set(blocks)
  const wgone = new Set(wires)
  const d = withGraph(doc, path, (g) => ({
    blocks: Object.fromEntries(Object.entries(g.blocks).filter(([k]) => !gone.has(k))),
    wires: Object.fromEntries(
      Object.entries(g.wires).filter(
        ([k, w]) => !wgone.has(k) && !gone.has(w.from.block) && !gone.has(w.to.block),
      ),
    ),
  }))
  const full = blocks.map((b) => join(path, b))
  return {
    ...d,
    layout: Object.fromEntries(
      Object.entries(d.layout).filter(([k]) => !full.some((f) => k === f || k.startsWith(f + '/'))),
    ),
  }
}

export const moveBlocks = (doc: Doc, path: string, pos: Record<string, { x: number; y: number }>): Doc => ({
  ...doc,
  layout: {
    ...doc.layout,
    ...Object.fromEntries(
      Object.entries(pos).map(([id, p]) => [
        join(path, id),
        { ...doc.layout[join(path, id)], x: p.x, y: p.y },
      ]),
    ),
  },
})
export const setPlace = (doc: Doc, full: string, patch: Partial<Doc['layout'][string]>): Doc => ({
  ...doc,
  layout: { ...doc.layout, [full]: { ...(doc.layout[full] ?? { x: 0, y: 0 }), ...patch } },
})
export function updateBlock(doc: Doc, full: string, f: (b: Block) => Block): Doc {
  return withGraph(doc, parentOf(full), (g) => ({
    ...g,
    blocks: { ...g.blocks, [leafOf(full)]: f(g.blocks[leafOf(full)]) },
  }))
}
export const setParam = (doc: Doc, full: string, name: string, v: Json) =>
  updateBlock(doc, full, (b) => ({ ...b, params: { ...b.params, [name]: v } }))

/** Ports in the direction the engine expects: outputs drive inputs. Physical terminals have no direction. */
export function portInfo(
  t: Terminals | undefined,
  name: string,
): (PortDef & { dir: 'in' | 'out' }) | undefined {
  const i = t?.inputs.find((p) => p.name === name)
  if (i) return { ...i, dir: 'in' }
  const o = t?.outputs.find((p) => p.name === name)
  return o && { ...o, dir: 'out' }
}

/** Why two terminals cannot be joined, or null. */
export function connectionProblem(
  g: Graph,
  term: Record<string, Terminals>,
  path: string,
  a: End,
  b: End,
): string | null {
  const pa = portInfo(term[join(path, a.block)], a.port),
    pb = portInfo(term[join(path, b.block)], b.port)
  if (!pa || !pb) return 'Unknown terminal'
  if (a.block === b.block && a.port === b.port) return 'Same terminal'
  if (!joinable(pa.kind, pb.kind))
    return `${article(kindName(pa.kind))} cannot join ${article(kindName(pb.kind)).toLowerCase()}`
  if (pa.kind !== 'signal')
    return Object.values(g.wires).some((w) => same(w, a, b) || same(w, b, a)) ? 'Already connected' : null
  if (pa.dir === pb.dir) return pa.dir === 'in' ? 'Both ends are inputs' : 'Both ends are outputs'
  return null
}
const same = (w: Wire, a: End, b: End) =>
  w.from.block === a.block && w.from.port === a.port && w.to.block === b.block && w.to.port === b.port
const article = (s: string) => (/^[aeiou]/.test(s) ? 'An ' : 'A ') + s
const single: Kind[] = ['electrical', 'rotation', 'translation', 'heat', 'magnetic', 'any']
const shaft = (k: Kind) => k === 'shaft' || k === 'rotation'
/** Pins join pins of their own kind, an open end fits to every single one, and older shafts to those of the library. */
export const joinable = (a: Kind, b: Kind) =>
  a === b ||
  (shaft(a) && shaft(b)) ||
  ((a === 'any' || b === 'any') && [a, b].every((k) => single.includes(k) || shaft(k)))
export const kindName = (k: Kind) =>
  ({
    signal: 'signal',
    power: 'power branch',
    electrical: 'circuit pin',
    shaft: 'shaft',
    ac: 'balanced three-phase terminal',
    grid: 'bus terminal',
    phases: 'pin with three phases',
    rotation: 'shaft',
    translation: 'terminal that moves in a line',
    heat: 'terminal for heat',
    magnetic: 'magnetic terminal',
    any: 'open end',
  })[k] ?? k

/** Connect two terminals. A signal input accepts one driver, so a new wire replaces the old one. */
export function connect(doc: Doc, path: string, term: Record<string, Terminals>, a: End, b: End): Doc {
  const g = graphAt(doc, path)
  if (connectionProblem(g, term, path, a, b)) return doc
  const pa = portInfo(term[join(path, a.block)], a.port)!
  let [from, to] = [a, b]
  if (pa.kind === 'signal' && pa.dir === 'in') [from, to] = [b, a]
  if (Object.values(g.wires).some((w) => same(w, from, to))) return doc
  let n = 1
  while (g.wires['w' + n]) n++
  return withGraph(doc, path, (q) => {
    const keep =
      pa.kind === 'signal'
        ? Object.entries(q.wires).filter(([, w]) => !(w.to.block === to.block && w.to.port === to.port))
        : Object.entries(q.wires)
    return { ...q, wires: { ...Object.fromEntries(keep), ['w' + n]: { from, to } } }
  })
}

export interface Clip {
  blocks: Record<string, Block>
  wires: Record<string, Wire>
  layout: Doc['layout']
}
export function copyItems(doc: Doc, path: string, ids: string[]): Clip {
  const g = graphAt(doc, path),
    s = new Set(ids)
  const layout: Doc['layout'] = {}
  for (const [k, v] of Object.entries(doc.layout))
    for (const id of ids) {
      const full = join(path, id)
      if (k === full || k.startsWith(full + '/')) layout[id + k.slice(full.length)] = v
    }
  return {
    blocks: Object.fromEntries(ids.filter((i) => g.blocks[i]).map((i) => [i, g.blocks[i]])),
    wires: Object.fromEntries(
      Object.entries(g.wires).filter(([, w]) => s.has(w.from.block) && s.has(w.to.block)),
    ),
    layout,
  }
}
export function pasteItems(doc: Doc, path: string, clip: Clip, dx = 30, dy = 30): [Doc, string[]] {
  const g = graphAt(doc, path)
  const map: Record<string, string> = {}
  const blocks = { ...g.blocks },
    wires = { ...g.wires },
    layout = { ...doc.layout }
  for (const [id, b] of Object.entries(clip.blocks)) {
    const nid = freshId({ blocks, wires }, b.type)
    map[id] = nid
    blocks[nid] = { ...structuredClone(b), name: freshName({ blocks, wires }, b.name) }
    for (const [k, v] of Object.entries(clip.layout))
      if (k === id || k.startsWith(id + '/'))
        layout[join(path, nid + k.slice(id.length))] = k === id ? { ...v, x: v.x + dx, y: v.y + dy } : v
  }
  let n = 1
  for (const w of Object.values(clip.wires)) {
    while (wires['w' + n]) n++
    wires['w' + n] = {
      ...w,
      from: { ...w.from, block: map[w.from.block] },
      to: { ...w.to, block: map[w.to.block] },
    }
  }
  return [{ ...withGraph(doc, path, () => ({ blocks, wires })), layout }, Object.values(map)]
}

/** Move the selected blocks into a new subsystem, creating a port for every wire that crosses. */
export function groupItems(
  doc: Doc,
  path: string,
  ids: string[],
  term: Record<string, Terminals>,
  subVersion = 1,
): [Doc, string] | null {
  const g = graphAt(doc, path)
  const inside = new Set(ids.filter((i) => g.blocks[i]))
  if (!inside.size) return null
  const sid = freshId(g, 'core.subsystem')
  const inner: Graph = { blocks: {}, wires: {} }
  const outer: Graph = { blocks: {}, wires: {} }
  const layout: Doc['layout'] = {}
  const pos = [...inside].map((i) => doc.layout[join(path, i)] ?? { x: 0, y: 0 })
  const x0 = Math.min(...pos.map((p) => p.x)),
    y0 = Math.min(...pos.map((p) => p.y)),
    x1 = Math.max(...pos.map((p) => p.x))
  for (const [id, b] of Object.entries(g.blocks)) (inside.has(id) ? inner : outer).blocks[id] = b
  for (const [k, v] of Object.entries(doc.layout)) {
    const id = [...inside].find((i) => k === join(path, i) || k.startsWith(join(path, i) + '/'))
    if (!id) {
      layout[k] = v
      continue
    }
    const rest = k.slice(join(path, id).length)
    layout[join(join(path, sid), id) + rest] = rest ? v : { ...v, x: v.x - x0 + 140, y: v.y - y0 + 40 }
  }
  const made: Record<string, string> = {}
  let nw = 1,
    ni = 0,
    no = 0
  const addInner = (from: End, to: End) => {
    inner.wires['w' + nw++] = { from, to }
  }
  const boundary = (key: string, dir: 'in' | 'out', kind: Kind, label: string, at: End) => {
    if (made[key]) return made[key]
    const type = dir === 'in' ? 'core.inport' : 'core.outport'
    const id = freshId(inner, type)
    made[key] = id
    inner.blocks[id] = { type, version: 1, name: label, params: { label, kind } }
    layout[join(join(path, sid), id)] =
      dir === 'in' ? { x: 0, y: 50 + 60 * ni++ } : { x: x1 - x0 + 320, y: 50 + 60 * no++ }
    const tp = kind === 'signal' ? (dir === 'in' ? 'y' : 'u') : 't'
    if (dir === 'in') {
      if (kind !== 'signal') addInner({ block: id, port: tp }, at)
    } else addInner(at, { block: id, port: tp })
    return id
  }
  for (const [wid, w] of Object.entries(g.wires)) {
    const a = inside.has(w.from.block),
      b = inside.has(w.to.block)
    if (a && b) {
      inner.wires['w' + nw++] = { from: w.from, to: w.to }
      continue
    }
    if (!a && !b) {
      outer.wires[wid] = w
      continue
    }
    const inEnd = a ? w.from : w.to
    const info = portInfo(term[join(path, inEnd.block)], inEnd.port)
    const kind = info?.kind ?? 'signal'
    const name = `${g.blocks[inEnd.block].name} ${info?.label ?? inEnd.port}`.trim()
    if (b) {
      // one input port per outside driver, however many blocks inside use it
      const id = boundary('in:' + w.from.block + '.' + w.from.port, 'in', kind, name, w.to)
      if (kind === 'signal') addInner({ block: id, port: 'y' }, w.to)
      outer.wires[wid] = { ...w, to: { block: sid, port: id } }
    } else {
      const id = boundary('out:' + w.from.block + '.' + w.from.port, 'out', kind, name, w.from)
      outer.wires[wid] = { ...w, from: { block: sid, port: id } }
    }
  }
  // several outside wires may now target the same subsystem input
  const seen = new Set<string>()
  for (const [k, w] of Object.entries(outer.wires)) {
    const key = `${w.from.block}.${w.from.port}>${w.to.block}.${w.to.port}`
    if (seen.has(key)) delete outer.wires[k]
    seen.add(key)
  }
  outer.blocks[sid] = {
    type: 'core.subsystem',
    version: subVersion,
    name: freshName(g, 'Subsystem'),
    graph: inner,
  }
  layout[join(path, sid)] = { x: Math.round((x0 + x1) / 20) * 10, y: y0 }
  return [{ ...withGraph(doc, path, () => outer), layout }, sid]
}

/** Everything that can change results. Names, notes and layout are left out. */
export function mathKey(doc: Doc): string {
  const strip = (g: Graph): unknown => ({
    b: Object.entries(g.blocks)
      .filter(([, b]) => b.type !== 'core.note')
      .sort(([a], [b]) => (a < b ? -1 : 1))
      .map(([k, b]) => [k, b.type, b.params ?? {}, b.graph ? strip(b.graph) : 0]),
    w: Object.values(g.wires)
      .map((w) => `${w.from.block}.${w.from.port}>${w.to.block}.${w.to.port}`)
      .sort(),
  })
  return JSON.stringify([strip(doc), doc.experiment])
}

// ---- text forms of vectors and matrices, as typed in the inspector

export function parseMatrix(s: string): number[][] | null {
  const t = s.trim().replace(/^\[|\]$/g, '')
  if (!t.trim()) return []
  const rows = t.split(/;|\n/).map((r) =>
    r
      .trim()
      .split(/[\s,]+/)
      .filter(Boolean)
      .map(Number),
  )
  return rows.some((r) => !r.length || r.some((v) => !Number.isFinite(v)) || r.length !== rows[0].length)
    ? null
    : rows
}
export function parseVector(s: string): number[] | null {
  const v = s
    .trim()
    .replace(/^\[|\]$/g, '')
    .split(/[\s,;]+/)
    .filter(Boolean)
    .map(Number)
  return v.length && v.every(Number.isFinite) ? v : null
}
export const matrixText = (m: Json): string =>
  Array.isArray(m)
    ? '[' + m.map((r) => (Array.isArray(r) ? r.join(' ') : String(r))).join('; ') + ']'
    : String(m)

export function formatNumber(v: number, digits = 5): string {
  if (!Number.isFinite(v)) return Number.isNaN(v) ? '–' : v > 0 ? '∞' : '−∞'
  if (v === 0) return '0'
  const a = Math.abs(v)
  const s =
    a >= 1e6 || a < 1e-4
      ? v
          .toExponential(Math.max(0, digits - 2))
          .replace(/\.?0+e/, 'e')
          .replace('e+', 'e')
      : String(+v.toPrecision(digits))
  return s.replace('-', '−')
}
