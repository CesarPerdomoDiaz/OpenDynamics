// Block outlines, terminal positions and orthogonal wire routes, all on a 10-unit grid.
import type { Doc, Graph, Kind, Place, PortDef, Terminals } from './types'
import { join } from './doc'

export interface Pt {
  x: number
  y: number
}
export type Side = 'left' | 'right' | 'top' | 'bottom'
export interface Spot extends Pt {
  side: Side
  port: PortDef
  dir: 'in' | 'out'
}
export interface Shape {
  w: number
  h: number
  spots: Record<string, Spot>
}

/** Measured values and the single phases of a block are drawn only if they are asked for. */
export const visible = (t: Terminals | undefined, place?: Place): Terminals => {
  const seen = (p: PortDef) => !p.probe || !!place?.shown?.includes(p.name)
  return { inputs: (t?.inputs ?? []).filter(seen), outputs: (t?.outputs ?? []).filter(seen) }
}

/** Wires that end anywhere on the bar of a bus. */
export const onBar = (k: Kind) => k === 'power' || k === 'grid'

/** So many letters of a port name fit into a block with names on one side, and with names on both. */
export const LETTERS = { one: 14, both: 9 }
/**
 * A block keeps its usual width, so that saved diagrams stay as they are. It gets wider only if names that are cut would
 * look the same, as "current reference" and "current limit" do. src/layout.jl counts the same way.
 */
export function lettersOf(inputs: PortDef[], outputs: PortDef[]) {
  const [a, b] = [inputs.length > 1, outputs.length > 1],
    usual = a && b ? LETTERS.both : LETTERS.one
  const alike = (ports: PortDef[]) => {
    const cut = ports.filter((p) => p.label.length > usual).map((p) => p.label.slice(0, usual - 1))
    return new Set(cut).size < cut.length
  }
  const longest = Math.max(0, ...[...(a ? inputs : []), ...(b ? outputs : [])].map((p) => p.label.length))
  return (a && alike(inputs)) || (b && alike(outputs)) ? Math.min(22, longest) : usual
}
function rectWidth(inputs: PortDef[], outputs: PortDef[]) {
  const [a, b] = [inputs.length > 1, outputs.length > 1],
    n = lettersOf(inputs, outputs)
  if (a && b) return 160 + (n > LETTERS.both ? 10 * Math.ceil(1.1 * (n - LETTERS.both)) : 0)
  return a || b ? 130 + (n > LETTERS.one ? 10 * Math.ceil(0.55 * (n - LETTERS.one)) : 0) : 80
}

export function shapeOf(shape: string, role: string, term: Terminals | undefined, place?: Place): Shape {
  const { inputs, outputs } = visible(term, place)
  const spots: Record<string, Spot> = {}
  const flip = !!place?.flip
  const put = (port: PortDef, dir: 'in' | 'out', side: Side, x: number, y: number) => {
    spots[port.name] = { x, y, side, port, dir }
  }
  const column = (ports: PortDef[], dir: 'in' | 'out', w: number, h: number, top = 0) => {
    const right = (dir === 'out') !== flip
    const y0 = top + Math.round((h - top - 20 * (ports.length + 1)) / 20) * 10
    ports.forEach((p, i) => put(p, dir, right ? 'right' : 'left', right ? w : 0, y0 + 20 * (i + 1)))
  }
  const tall = (min: number) => Math.max(min, 20 * (Math.max(inputs.length, outputs.length) + 1))
  let w = 80,
    h = tall(60)
  if (role === 'bus') {
    w = place?.w ?? 360
    h = 20
    inputs.filter((p) => onBar(p.kind)).forEach((p) => put(p, 'in', 'bottom', w / 2, h / 2))
    column(outputs, 'out', w, h)
    return { w, h, spots }
  }
  if (role === 'device' || role === 'ems') {
    w = 160
    const sig = inputs.filter((p) => p.kind === 'signal')
    h = Math.max(80, 20 * (Math.max(sig.length, outputs.length) + 2))
    inputs
      .filter((p) => p.kind === 'power')
      .forEach((p) => put(p, 'in', flip ? 'bottom' : 'top', w / 2, flip ? h : 0))
    const right = !flip
    sig.forEach((p, i) => put(p, 'in', right ? 'left' : 'right', right ? 0 : w, 30 + 20 * i))
    outputs.forEach((p, i) => put(p, 'out', right ? 'right' : 'left', right ? w : 0, 30 + 20 * i))
    return { w, h, spots }
  }
  if (shape === 'ground') {
    inputs.forEach((p) => put(p, 'in', 'top', 20, 0))
    return { w: 40, h: 30, spots }
  }
  if (shape === 'element') {
    w = 80
    h = 40
    const [p, n] = [inputs.find((q) => q.kind !== 'signal'), outputs.find((q) => q.kind !== 'signal')]
    if (p) put(p, 'in', flip ? 'right' : 'left', flip ? w : 0, 20)
    if (n) put(n, 'out', flip ? 'left' : 'right', flip ? 0 : w, 20)
    inputs.filter((q) => q.kind === 'signal').forEach((q, i) => put(q, 'in', 'top', 40 + 20 * i, 0))
    outputs.filter((q) => q.kind === 'signal').forEach((q, i) => put(q, 'out', 'bottom', 40 + 20 * i, h))
    return { w, h, spots }
  }
  if (shape === 'physical' || shape === 'terminal') {
    // Shafts and three-phase terminals sit left and right (or, for something that hangs on a node, on top). Signals
    // take the sides that are left over, and otherwise go in at the top and out at the bottom.
    const [ai, bi] = [inputs.filter((p) => p.kind !== 'signal'), inputs.filter((p) => p.kind === 'signal')],
      [ao, bo] = [outputs.filter((p) => p.kind !== 'signal'), outputs.filter((p) => p.kind === 'signal')]
    const hang = shape === 'terminal',
      top = !hang && ai.length > 0,
      bottom = !hang && ao.length > 0
    w = Math.max(hang ? 80 : 100, 20 * ((top ? bi.length : 0) + 1), 20 * ((bottom ? bo.length : 0) + 1))
    h = Math.max(
      hang ? 60 : 80,
      20 * (Math.max(top ? ai.length : bi.length, bottom ? ao.length : bo.length) + 1),
    )
    const row = (ports: PortDef[], dir: 'in' | 'out', side: Side, y: number) =>
      ports.forEach((p, i) =>
        put(p, dir, side, Math.round((w - 20 * (ports.length - 1)) / 20) * 10 + 20 * i, y),
      )
    if (hang) row(ai, 'in', flip ? 'bottom' : 'top', flip ? h : 0)
    else column(ai, 'in', w, h)
    top ? row(bi, 'in', 'top', 0) : column(bi, 'in', w, h)
    if (!hang) column(ao, 'out', w, h)
    bottom ? row(bo, 'out', 'bottom', h) : column(bo, 'out', w, h)
    return { w, h, spots }
  }
  if (shape === 'sum' && inputs.length <= 3) {
    w = h = 40
    const sides: [Side, number, number][] =
      inputs.length === 3
        ? [
            ['left', 0, 20],
            ['top', 20, 0],
            ['bottom', 20, 40],
          ]
        : [
            ['left', 0, 20],
            ['bottom', 20, 40],
          ]
    inputs.forEach((p, i) => {
      const [s, x, y] = sides[i]
      put(p, 'in', s === 'left' && flip ? 'right' : s, s === 'left' && flip ? w : x, y)
    })
    outputs.forEach((p) => put(p, 'out', flip ? 'left' : 'right', flip ? 0 : w, 20))
    return { w, h, spots }
  }
  if (shape === 'bar') w = 10
  else if (shape === 'gain' || shape === 'scope' || shape === 'terminator') w = 60
  else if (shape === 'port') {
    w = 70
    h = 40
  } else if (shape === 'subsystem') {
    w = 140
    h = tall(80)
  } else if (shape === 'note') return { w: place?.w ?? 220, h: 60, spots }
  else w = rectWidth(inputs, outputs)
  column(inputs, 'in', w, h)
  column(outputs, 'out', w, h)
  return { w, h, spots }
}

const out: Record<Side, Pt> = {
  left: { x: -1, y: 0 },
  right: { x: 1, y: 0 },
  top: { x: 0, y: -1 },
  bottom: { x: 0, y: 1 },
}
const STUB = 15

export interface Box {
  x: number
  y: number
  w: number
  h: number
}

/** An orthogonal polyline between two terminals. Feedback wires run underneath whatever they pass. */
export function route(a: Pt & { side: Side }, b: Pt & { side: Side }, boxes: Box[], lane = 0): Pt[] {
  const p = { x: a.x + out[a.side].x * STUB, y: a.y + out[a.side].y * STUB }
  const q = { x: b.x + out[b.side].x * STUB, y: b.y + out[b.side].y * STUB }
  const ah = a.side === 'left' || a.side === 'right',
    bh = b.side === 'left' || b.side === 'right'
  let mid: Pt[]
  if (ah && bh) {
    const d = out[a.side].x
    if (a.side !== b.side && (q.x - p.x) * d >= 0) {
      const m = Math.round((p.x + q.x) / 20) * 10
      mid =
        a.y === b.y
          ? []
          : [
              { x: m, y: p.y },
              { x: m, y: q.y },
            ]
    } else if (a.side === b.side) {
      const m = d > 0 ? Math.max(p.x, q.x) : Math.min(p.x, q.x)
      mid = [
        { x: m, y: p.y },
        { x: m, y: q.y },
      ]
    } else {
      const y = under(boxes, p, q) + lane * 10
      mid = [p, { x: p.x, y }, { x: q.x, y }, q]
    }
  } else if (ah !== bh) {
    const [h, v, flipped] = ah ? [p, q, false] : [q, p, true]
    const hs = ah ? a.side : b.side,
      vs = ah ? b.side : a.side
    const reachable = (v.x - h.x) * out[hs].x >= -STUB && (h.y - v.y) * out[vs].y >= -STUB
    let pts: Pt[]
    if (reachable) pts = [{ x: v.x, y: h.y }]
    else {
      const below =
        vs === 'bottom'
          ? Math.max(under(boxes, h, v) + lane * 10, v.y)
          : Math.min(over(boxes, h, v) - lane * 10, v.y)
      pts = [h, { x: h.x, y: below }, { x: v.x, y: below }]
    }
    mid = flipped ? pts.reverse() : pts
  } else {
    const d = out[a.side].y
    if (a.side !== b.side && (q.y - p.y) * d >= 0) {
      const m = Math.round((p.y + q.y) / 20) * 10
      mid =
        a.x === b.x
          ? []
          : [
              { x: p.x, y: m },
              { x: q.x, y: m },
            ]
    } else {
      const y = d > 0 ? Math.max(p.y, q.y) : Math.min(p.y, q.y)
      mid = [
        { x: p.x, y },
        { x: q.x, y },
      ]
    }
  }
  return tidy([a, ...mid, b])
}
const spanned = (boxes: Box[], a: Pt, b: Pt) => {
  const [x0, x1] = [Math.min(a.x, b.x), Math.max(a.x, b.x)],
    [y0, y1] = [Math.min(a.y, b.y) - 60, Math.max(a.y, b.y) + 60]
  return boxes.filter((r) => r.x < x1 && r.x + r.w > x0 && r.y < y1 && r.y + r.h > y0)
}
const under = (boxes: Box[], a: Pt, b: Pt) =>
  Math.max(a.y, b.y, ...spanned(boxes, a, b).map((r) => r.y + r.h)) + 30
const over = (boxes: Box[], a: Pt, b: Pt) => Math.min(a.y, b.y, ...spanned(boxes, a, b).map((r) => r.y)) - 30

type Seg = { h: boolean; c: number; lo: number; hi: number; key: string }
const segments = (pts: Pt[], key: string): Seg[] =>
  pts.slice(1).map((q, i) => {
    const p = pts[i],
      h = p.y === q.y
    return h
      ? { h, c: p.y, lo: Math.min(p.x, q.x), hi: Math.max(p.x, q.x), key }
      : { h, c: p.x, lo: Math.min(p.y, q.y), hi: Math.max(p.y, q.y), key }
  })
const hits = (pts: Pt[], boxes: Box[]) =>
  segments(pts, '').some((s) =>
    boxes.some((r) =>
      s.h
        ? s.c > r.y && s.c < r.y + r.h && s.hi > r.x && s.lo < r.x + r.w
        : s.c > r.x && s.c < r.x + r.w && s.hi > r.y && s.lo < r.y + r.h,
    ),
  )

/**
 * A route around the blocks, used when the plain one would pass under some. Searches the lines that run
 * along block edges for the path with the least length and fewest bends, and keeps off wires that carry
 * another signal. Returns null when there is no such path or the neighbourhood is too crowded to search.
 */
export function detour(
  a: Pt & { side: Side },
  b: Pt & { side: Side },
  all: Box[],
  used: Seg[],
  key: string,
): Pt[] | null {
  const p = { x: a.x + out[a.side].x * STUB, y: a.y + out[a.side].y * STUB },
    q = { x: b.x + out[b.side].x * STUB, y: b.y + out[b.side].y * STUB }
  const near = {
    x0: Math.min(p.x, q.x) - 150,
    x1: Math.max(p.x, q.x) + 150,
    y0: Math.min(p.y, q.y) - 200,
    y1: Math.max(p.y, q.y) + 200,
  }
  const boxes = all.filter(
    (r) => r.x < near.x1 && r.x + r.w > near.x0 && r.y < near.y1 && r.y + r.h > near.y0,
  )
  if (boxes.length > 40) return null
  // the name under a block counts as part of it, except where the wire itself leaves downwards
  const own = (r: Box) =>
    [a, b].some((e) => e.side === 'bottom' && e.y === r.y + r.h && e.x > r.x && e.x < r.x + r.w)
  const solid = boxes.map((r) => ({ x: r.x - 5, y: r.y - 5, w: r.w + 10, h: r.h + (own(r) ? 10 : 27) }))
  const lines = (v: number[]) => [...new Set(v)].sort((x, y) => x - y)
  const xs = lines([p.x, q.x, ...boxes.flatMap((r) => [r.x - 15, r.x - 25, r.x + r.w + 15, r.x + r.w + 25])]),
    ys = lines([
      p.y,
      q.y,
      ...boxes.flatMap((r) => [r.y - 15, r.y - 25, r.y + r.h + 30, r.y + r.h + 40, r.y + r.h + 50]),
    ])
  const nx = xs.length,
    id = (i: number, j: number, h: number) => (j * nx + i) * 2 + h
  const cost = new Map<number, number>(),
    from = new Map<number, number>(),
    heap: [number, number][] = []
  const push = (c: number, n: number) => {
    let i = heap.push([c, n]) - 1
    while (i) {
      const k = (i - 1) >> 1
      if (heap[k][0] <= heap[i][0]) break
      ;[heap[k], heap[i]] = [heap[i], heap[k]]
      i = k
    }
  }
  const pop = () => {
    const r = heap[0],
      l = heap.pop()!
    if (heap.length) {
      heap[0] = l
      for (let i = 0; ;) {
        let k = 2 * i + 1
        if (k >= heap.length) break
        if (k + 1 < heap.length && heap[k + 1][0] < heap[k][0]) k++
        if (heap[i][0] <= heap[k][0]) break
        ;[heap[k], heap[i]] = [heap[i], heap[k]]
        i = k
      }
    }
    return r
  }
  const horizontal = (s: Side) => (s === 'left' || s === 'right' ? 1 : 0)
  const start = id(xs.indexOf(p.x), ys.indexOf(p.y), horizontal(a.side)),
    goalI = xs.indexOf(q.x),
    goalJ = ys.indexOf(q.y)
  // only segments that lie on a grid line matter; look them up by that line
  const on = [new Map<number, Seg[]>(ys.map((c) => [c, []])), new Map<number, Seg[]>(xs.map((c) => [c, []]))]
  for (const u of used) on[u.h ? 0 : 1].get(u.c)?.push(u)
  const known = new Map<number, number>() // each piece of the grid is asked for from both ends and both directions
  const step = (h: boolean, c: number, lo: number, hi: number) => {
    if (
      solid.some((r) =>
        h
          ? c > r.y && c < r.y + r.h && hi > r.x && lo < r.x + r.w
          : c > r.x && c < r.x + r.w && hi > r.y && lo < r.y + r.h,
      )
    )
      return Infinity
    // Going along with a wire from the same terminal is cheaper, however many there are. A discount for each of them
    // would make a way that costs less than nothing, and the search would go round in it for ever.
    let w = hi - lo,
      shared = 0
    for (const u of on[h ? 0 : 1].get(c)!)
      if (u.lo < hi && u.hi > lo) {
        if (u.key === key) shared = Math.max(shared, Math.min(hi, u.hi) - Math.max(lo, u.lo))
        else w += 300
      }
    return w - 0.5 * shared
  }
  cost.set(start, 0)
  push(0, start)
  while (heap.length) {
    const [c, n] = pop()
    if (c > cost.get(n)!) continue
    const h = n & 1,
      i = (n >> 1) % nx,
      j = Math.floor((n >> 1) / nx)
    if (i === goalI && j === goalJ) {
      const pts: Pt[] = [b, q]
      for (let k: number | undefined = n; k !== undefined; k = from.get(k))
        pts.push({ x: xs[(k >> 1) % nx], y: ys[Math.floor((k >> 1) / nx)] })
      return tidy([...pts, a].reverse())
    }
    for (const [di, dj] of [
      [1, 0],
      [-1, 0],
      [0, 1],
      [0, -1],
    ]) {
      const I = i + di,
        J = j + dj
      if (I < 0 || J < 0 || I >= nx || J >= ys.length) continue
      const nh = di ? 1 : 0,
        piece = id(Math.min(i, I), Math.min(j, J), nh)
      const w =
        known.get(piece) ??
        step(
          !!di,
          di ? ys[j] : xs[i],
          di ? Math.min(xs[i], xs[I]) : Math.min(ys[j], ys[J]),
          di ? Math.max(xs[i], xs[I]) : Math.max(ys[j], ys[J]),
        )
      known.set(piece, w)
      const t =
          c + w + (nh !== h ? 25 : 0) + (I === goalI && J === goalJ && nh !== horizontal(b.side) ? 25 : 0),
        m = id(I, J, nh)
      if (t < (cost.get(m) ?? Infinity)) {
        cost.set(m, t)
        from.set(m, n)
        push(t, m)
      }
    }
  }
  return null
}

function tidy(pts: Pt[]): Pt[] {
  const r: Pt[] = []
  for (const p of pts) {
    const n = r.length
    if (n && r[n - 1].x === p.x && r[n - 1].y === p.y) continue
    if (
      n > 1 &&
      ((r[n - 2].x === r[n - 1].x && r[n - 1].x === p.x) || (r[n - 2].y === r[n - 1].y && r[n - 1].y === p.y))
    )
      r[n - 1] = { x: p.x, y: p.y }
    else r.push({ x: p.x, y: p.y })
  }
  return r
}

/** Last point shared by two routes that leave the same terminal, which is where a junction dot goes. */
export function divergence(a: Pt[], b: Pt[]): Pt | null {
  if (a[0].x !== b[0].x || a[0].y !== b[0].y) return null
  let cur = a[0]
  for (let i = 1; i < Math.min(a.length, b.length); i++) {
    const [p, q] = [a[i], b[i]]
    if (p.x === q.x && p.y === q.y) {
      cur = p
      continue
    }
    const dp = { x: Math.sign(p.x - cur.x), y: Math.sign(p.y - cur.y) },
      dq = { x: Math.sign(q.x - cur.x), y: Math.sign(q.y - cur.y) }
    if (dp.x !== dq.x || dp.y !== dq.y) return cur
    const lp = Math.abs(p.x - cur.x) + Math.abs(p.y - cur.y),
      lq = Math.abs(q.x - cur.x) + Math.abs(q.y - cur.y)
    return lp < lq ? p : q
  }
  return null
}

export function pathData(pts: Pt[], r = 5): string {
  if (pts.length < 2) return ''
  let s = `M${pts[0].x},${pts[0].y}`
  for (let i = 1; i < pts.length - 1; i++) {
    const [a, b, c] = [pts[i - 1], pts[i], pts[i + 1]]
    const k = Math.min(r, Math.hypot(b.x - a.x, b.y - a.y) / 2, Math.hypot(c.x - b.x, c.y - b.y) / 2)
    const u = { x: Math.sign(b.x - a.x), y: Math.sign(b.y - a.y) },
      v = { x: Math.sign(c.x - b.x), y: Math.sign(c.y - b.y) }
    s += `L${b.x - u.x * k},${b.y - u.y * k}Q${b.x},${b.y} ${b.x + v.x * k},${b.y + v.y * k}`
  }
  const e = pts[pts.length - 1]
  return s + `L${e.x},${e.y}`
}

const pieces = new WeakMap<Drawn, Seg[]>()
export interface Drawn {
  id: string
  pts: Pt[]
  dots: Pt[]
  kind: Kind
  broken: boolean
}

/** Routes for every wire of one diagram. `pos` overrides stored positions while dragging. With `before`, the
 *  routes of the settled diagram, only wires that share a terminal with a moved block are routed again. */
export function routeAll(
  g: Graph,
  doc: Doc,
  path: string,
  shapes: Record<string, Shape>,
  roles: Record<string, string>,
  pos: Record<string, Pt>,
  before?: Drawn[],
): Drawn[] {
  const source = (w: Graph['wires'][string]) => w.from.block + '.' + w.from.port
  const moved = new Set(
      Object.values(g.wires)
        .filter((w) => pos[w.from.block] || pos[w.to.block])
        .map(source),
    ),
    old = new Map(before?.map((d) => [d.id, d]))
  const at = (id: string): Pt => pos[id] ?? doc.layout[join(path, id)] ?? { x: 0, y: 0 }
  const boxes = Object.keys(g.blocks).map((id) => ({ ...at(id), w: shapes[id].w, h: shapes[id].h }))
  const res: Drawn[] = []
  const bySource = new Map<string, number[]>()
  let lane = 0
  const used: Seg[] = []
  for (const [id, w] of Object.entries(g.wires)) {
    const sa = shapes[w.from.block],
      sb = shapes[w.to.block]
    if (!sa || !sb) continue
    const pa = sa.spots[w.from.port],
      pb = sb.spots[w.to.port]
    const oa = at(w.from.block),
      ob = at(w.to.block)
    // an open end takes the kind of what it closes
    const kind = (pa?.port.kind === 'any' ? pb?.port.kind : pa?.port.kind) ?? pb?.port.kind ?? 'signal',
      key = source(w)
    const bar =
      kind === 'power' || (kind === 'grid' && [w.from.block, w.to.block].some((q) => roles[q] === 'bus'))
    const same = moved.has(key) ? undefined : old.get(id)
    if (same) {
      if (!bar) {
        if (!pieces.has(same)) pieces.set(same, segments(same.pts, key))
        used.push(...pieces.get(same)!)
      }
      res.push(same)
      continue
    }
    let A = { x: oa.x + (pa?.x ?? sa.w), y: oa.y + (pa?.y ?? sa.h / 2), side: pa?.side ?? ('right' as Side) }
    let B = { x: ob.x + (pb?.x ?? 0), y: ob.y + (pb?.y ?? sb.h / 2), side: pb?.side ?? ('left' as Side) }
    if (bar) {
      const slide = (bus: Pt, s: Shape, end: Pt & { side: Side }) => {
        // a line leaves its end sideways and turns to the bar, or meets the end of the bar
        const to = end.x + (end.side === 'right' ? 20 : end.side === 'left' ? -20 : 0)
        if (end.side === 'right' && to < bus.x) return { x: bus.x, y: bus.y + s.h / 2, side: 'left' as Side }
        if (end.side === 'left' && to > bus.x + s.w)
          return { x: bus.x + s.w, y: bus.y + s.h / 2, side: 'right' as Side }
        const x = Math.min(Math.max(to, bus.x + 10), bus.x + s.w - 10)
        return { x, y: bus.y + s.h / 2, side: (end.y > bus.y ? 'bottom' : 'top') as Side }
      }
      if (roles[w.from.block] === 'bus') A = slide(oa, sa, B)
      else if (roles[w.to.block] === 'bus') B = slide(ob, sb, A)
    }
    const straightDrop = bar && A.x === B.x && (A.side === 'top' || A.side === 'bottom') && A.side !== B.side
    const back = kind === 'signal' && A.side === 'right' && B.x < A.x + 30
    let pts = straightDrop ? [A, B].map(({ x, y }) => ({ x, y })) : route(A, B, boxes, back ? lane++ % 6 : 0)
    if (!bar) {
      if (hits(pts, boxes)) pts = detour(A, B, boxes, used, key) ?? pts
      used.push(...segments(pts, key))
    }
    if (!bar) bySource.set(key, [...(bySource.get(key) ?? []), res.length])
    res.push({ id, pts, dots: [], kind, broken: !pa || !pb })
  }
  for (const group of bySource.values())
    for (let i = 0; i < group.length; i++)
      for (let j = i + 1; j < group.length; j++) {
        const d = divergence(res[group[i]].pts, res[group[j]].pts)
        const s = res[group[i]].pts[0]
        if (d && !(d.x === s.x && d.y === s.y) && !res[group[i]].dots.some((q) => q.x === d.x && q.y === d.y))
          res[group[i]].dots.push(d)
      }
  return res
}
