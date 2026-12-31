import { memo, useCallback, useEffect, useMemo, useRef, useState } from 'react'
import {
  Background,
  BackgroundVariant,
  ConnectionMode,
  Controls,
  Handle,
  MiniMap,
  NodeResizeControl,
  Position,
  ReactFlow,
  SelectionMode,
  useOnViewportChange,
  useReactFlow,
  type Connection,
  type Edge,
  type EdgeProps,
  type Node,
  type NodeProps,
  type OnNodesChange,
} from '@xyflow/react'
import { allTerminals, currentRun, useStore } from './store'
import { connectionProblem, graphAt, join, leafOf, moveBlocks, portInfo, setPlace } from './doc'
import { lettersOf, onBar, pathData, routeAll, shapeOf, type Drawn, type Pt, type Shape } from './route'
import { BlockSymbol, paramValue } from './Symbol'
import type { Block, BlockType, End } from './types'
import { QuickAdd } from './Palette'
import { flowOf } from './flow'

type Data = {
  block: Block
  def?: BlockType
  shape: Shape
  problem: 'error' | 'warning' | null
  full: string
  flip: boolean
  mark?: string
  /** a ground that holds something that moves */
  wall?: boolean
  /** what the load flow found here */
  flow?: string
}
type BlockNode = Node<Data, 'block'>
type WireEdge = Edge<{ drawn: Drawn; mark?: string; several: boolean }, 'wire'>
const sides = { left: Position.Left, right: Position.Right, top: Position.Top, bottom: Position.Bottom }

// React Flow does not draw a wire that starts at a 'target'. Pins and bus terminals have no direction.
const handleType = (q: { dir: 'in' | 'out'; port: { kind: string } }) =>
  q.dir === 'in' && q.port.kind === 'signal' ? ('target' as const) : ('source' as const)

const BlockView = memo(function BlockView({ data, selected }: NodeProps<BlockNode>) {
  const { block, def, shape, problem, flip } = data
  const kind = def?.shape ?? 'unknown',
    role = def?.role ?? 'block'
  const signs = kind === 'sum' ? String(paramValue(block, def, 'signs')) : ''
  const many = (dir: 'in' | 'out') =>
    Object.values(shape.spots).filter((q) => q.port.kind === 'signal' && q.dir === dir).length > 1
  // which way the symbol moves to make room for labels
  const at = (side: string) =>
    Object.values(shape.spots).filter((q) => q.port.kind === 'signal' && q.side === side).length
  const physical = kind === 'physical' || kind === 'terminal',
    left = at('left') > 1,
    right = at('right') > 1
  // pins of a circuit say what they are, unless there are only two of them
  const circuit = role === 'part' || role === 'joint' || role === 'grid',
    named =
      circuit &&
      Object.values(shape.spots).filter((q) => q.port.kind !== 'signal').length >
        (kind === 'terminal' ? 1 : 2)
  // the only shaft, or the only place for heat, is told by its colour
  const alone = (k: string) =>
    k !== 'electrical' && Object.values(shape.spots).filter((q) => q.port.kind === k).length === 1
  const crowdedBelow = (kind === 'physical' || kind === 'element') && at('bottom') > 0 && !at('top')
  const cls = [
    'blk',
    `shape-${role === 'bus' ? 'bus' : role === 'device' || role === 'ems' ? 'device' : kind}`,
    selected && 'selected',
    problem && `has-${problem}`,
    [...(def?.inputs ?? []), ...(def?.outputs ?? [])].some((p) => p.kind === 'grid') && 'dom-grid',
    [...(def?.inputs ?? []), ...(def?.outputs ?? [])].some((p) => p.kind === 'ac')
      ? 'dom-ac'
      : [...(def?.inputs ?? []), ...(def?.outputs ?? [])].some((p) => p.kind === 'shaft') && 'dom-shaft',
    flip && 'flip',
    crowdedBelow && 'name-above',
    role === 'ems' && 'ems',
    circuit && 'part',
    kind === 'terminal' && named && 'labelled',
    data.mark && `mark-${data.mark}`,
  ]
    .filter(Boolean)
    .join(' ')
  const labelled = kind !== 'sum' && kind !== 'bar' && kind !== 'scope',
    ports = (dir: 'in' | 'out') =>
      Object.values(shape.spots)
        .filter((q) => q.dir === dir)
        .map((q) => q.port),
    chars =
      role === 'device' || role === 'ems' ? 10 : kind === 'rect' ? lettersOf(ports('in'), ports('out')) : 14
  return (
    <div
      className={cls}
      style={{ width: shape.w, height: shape.h }}
      data-testid={`block-${leafOf(data.full)}`}
    >
      {kind === 'gain' && (
        <svg className="outline" viewBox="0 0 60 60" preserveAspectRatio="none">
          <path d={flip ? 'M59 1L1 30l58 29z' : 'M1 1l58 29L1 59z'} />
        </svg>
      )}
      {kind === 'note' ? (
        <div className="note-text">{String(paramValue(block, def, 'text'))}</div>
      ) : role === 'bus' ? null : (
        <div
          className={`face ${labelled && role === 'block' && kind !== 'subsystem' && kind !== 'element' && (physical ? left !== right : many('in') !== many('out')) ? ((physical ? left : many('in') !== flip) ? 'aside-right' : 'aside-left') : ''}`}
        >
          <BlockSymbol block={block} def={data.wall && def ? { ...def, symbol: 'wall' } : def} />
        </div>
      )}
      {Object.values(shape.spots).map((s) => (
        <div key={s.port.name}>
          <Handle
            id={s.port.name}
            type={handleType(s)}
            position={sides[s.side]}
            className={`port ${s.port.kind} ${s.dir} side-${s.side} ${role === 'bus' && onBar(s.port.kind) ? 'rail' : ''}`}
            style={
              role === 'bus' && onBar(s.port.kind)
                ? { left: 0, top: 0, width: shape.w, height: shape.h }
                : { left: s.x, top: s.y }
            }
            title={`${s.port.label}${s.port.unit ? ` [${s.port.unit}]` : ''}${s.port.width > 1 ? `, ${s.port.width} values` : ''}${s.port.doc ? ` — ${s.port.doc}` : ''}`}
            aria-label={`${block.name} ${s.port.label}`}
          />
          {kind === 'sum' && s.dir === 'in' && (
            <span className={`sign side-${s.side}`} style={{ left: s.x, top: s.y }}>
              {signs[Number(s.port.name.slice(1)) - 1] === '-' ? '−' : '+'}
            </span>
          )}
          {labelled &&
            s.port.label &&
            role !== 'bus' &&
            kind !== 'element' &&
            (s.port.kind === 'signal' || (named && !s.port.label.startsWith('abc') && !alone(s.port.kind))) &&
            ((named && kind !== 'terminal') ||
              (named && s.port.kind !== 'signal') ||
              Object.values(shape.spots).filter((q) => q.port.kind === 'signal' && q.dir === s.dir).length >
                1 ||
              kind === 'subsystem' ||
              (kind === 'physical' && (s.side === 'top' || s.side === 'bottom')) ||
              role === 'device' ||
              role === 'ems') && (
              <span
                className={`port-label side-${s.side} ${s.port.kind === 'signal' ? '' : 'pin'}`}
                style={{ left: s.x, top: s.y }}
              >
                {s.port.label.length > chars ? s.port.label.slice(0, chars - 1) + '…' : s.port.label}
              </span>
            )}
        </div>
      ))}
      {kind !== 'note' && (
        <div className="blk-name">
          {block.name}
          {data.flow && <span className="flow">{data.flow}</span>}
        </div>
      )}
      {problem && (
        <div className={`flag ${problem}`} aria-label={problem}>
          {problem === 'error' ? '!' : '?'}
        </div>
      )}
      {selected && role === 'bus' && (
        <NodeResizeControl
          position="right"
          minWidth={120}
          maxWidth={4000}
          minHeight={20}
          maxHeight={20}
          className="bus-grip"
        />
      )}
    </div>
  )
})

const WireView = memo(function WireView({ data, selected, id }: EdgeProps<WireEdge>) {
  const d = data!.drawn
  const path = pathData(d.pts, d.kind === 'electrical' ? 0 : d.kind === 'signal' ? 3 : 5)
  const e = d.pts[d.pts.length - 1],
    f = d.pts[d.pts.length - 2] ?? e
  const a = Math.abs(e.x - f.x) >= Math.abs(e.y - f.y) ? (e.x >= f.x ? 0 : 180) : e.y > f.y ? 90 : -90
  return (
    <g
      className={`wire ${d.kind} ${data!.several ? 'several' : ''} ${selected ? 'selected' : ''} ${d.broken ? 'broken' : ''} ${data!.mark ? `mark-${data!.mark}` : ''}`}
      data-wire={id}
      data-testid={`wire-${id}`}
    >
      <path d={path} className="wire-hit" />
      <path d={path} className="wire-line" />
      {d.kind === 'signal' && (
        <path d="M-8 -4L0 0L-8 4z" className="arrow" transform={`translate(${e.x} ${e.y}) rotate(${a})`} />
      )}
      {d.dots.map((p, i) => (
        <circle key={i} cx={p.x} cy={p.y} r={3.5} className="junction" />
      ))}
    </g>
  )
})
const nodeTypes = { block: BlockView }
const edgeTypes = { wire: WireView }

export function Canvas() {
  const preview = useStore((s) => s.preview),
    own = useStore((s) => s.doc),
    doc = preview?.doc ?? own,
    path = useStore((s) => s.path),
    types = useStore((s) => s.types),
    ownTerminals = useStore((s) => s.terminals),
    terminals = preview?.terminals ?? ownTerminals,
    marks = preview?.marks,
    loadFlow = useStore((s) => (s.showFlow && !s.preview ? s.loadFlow : null))
  const selected = useStore((s) => s.selected),
    selectedWires = useStore((s) => s.selectedWires),
    diagnostics = useStore((s) => s.diagnostics)
  const focus = useStore((s) => s.focusRequest)
  const [drag, setDrag] = useState<Record<string, Pt>>({})
  const [quick, setQuick] = useState<{ x: number; y: number; sx: number; sy: number; from?: End } | null>(
    null,
  )
  const flow = useReactFlow(),
    [far, setFar] = useState(false)
  useOnViewportChange({ onChange: (v) => setFar(v.zoom < 0.35) })
  const box = useRef<HTMLDivElement>(null)
  const g = graphAt(doc, path)

  const term = useMemo(() => allTerminals({ doc, path, types, terminals }), [doc, path, types, terminals])
  const problems = useMemo(() => {
    const m: Record<string, 'error' | 'warning'> = {}
    for (const d of diagnostics)
      for (const b of [d.block, ...d.related]) {
        if (!b) continue
        const parts = b.split('/')
        parts.forEach((_, i) => {
          const p = parts.slice(0, i + 1).join('/')
          if (d.severity !== 'info' && m[p] !== 'error') m[p] = d.severity as 'error'
        })
      }
    return m
  }, [diagnostics])
  const shapes = useMemo(() => {
    // a measured value with a wire is drawn, whether it is ticked or not
    const wired: Record<string, string[]> = {}
    for (const w of Object.values(g.wires))
      for (const e of [w.from, w.to]) (wired[e.block] ??= []).push(e.port)
    return Object.fromEntries(
      Object.entries(g.blocks).map(([id, b]) => {
        const def = types[b.type],
          place = doc.layout[join(path, id)]
        return [
          id,
          shapeOf(
            def?.shape ?? 'rect',
            def?.role ?? 'block',
            term[join(path, id)],
            wired[id]
              ? { ...(place ?? { x: 0, y: 0 }), shown: [...(place?.shown ?? []), ...wired[id]] }
              : place,
          ),
        ]
      }),
    )
  }, [g, types, term, doc.layout, path])
  const roles = useMemo(
    () => Object.fromEntries(Object.entries(g.blocks).map(([id, b]) => [id, types[b.type]?.role ?? 'block'])),
    [g, types],
  )

  // A ground holds whatever is joined to it. For a shaft or a rod it is drawn as a wall.
  const walls = useMemo(() => {
    const still = new Set<string>()
    for (const w of Object.values(g.wires))
      for (const [a, b] of [
        [w.from, w.to],
        [w.to, w.from],
      ])
        if (types[g.blocks[a.block]?.type]?.role === 'ground') {
          const kind = portInfo(term[join(path, b.block)], b.port)?.kind ?? ''
          if (['shaft', 'rotation', 'translation'].includes(kind)) still.add(a.block)
        }
    return still
  }, [g, types, term, path])

  // Unchanged blocks keep their node object, so moving one block in a large diagram redraws only that one.
  const cache = useRef(new Map<string, { key: unknown[]; node: BlockNode }>())
  const nodes = useMemo(() => {
    const sel = new Set(selected),
      next = new Map<string, { key: unknown[]; node: BlockNode }>()
    const r = Object.entries(g.blocks).map(([id, block]) => {
      const full = join(path, id),
        place = doc.layout[full],
        p = drag[id] ?? place ?? { x: 0, y: 0 }
      const key = [
        block,
        place,
        term[full],
        types[block.type],
        sel.has(id),
        problems[full] ?? null,
        p.x,
        p.y,
        marks?.[full],
        flowOf(loadFlow, full, !!place?.flip),
        walls.has(id),
      ]
      const old = cache.current.get(full)
      if (old && old.key.every((v, i) => v === key[i])) {
        next.set(full, old)
        return old.node
      }
      const sh = shapes[id]
      const node: BlockNode = {
        // Terminal positions are known exactly. Without them React Flow forgets a node's terminals each time it
        // is redrawn until the browser has measured it again, and a wire dropped in that moment is lost.
        handles: Object.values(sh.spots).map((q) => {
          const rail = roles[id] === 'bus' && onBar(q.port.kind),
            w = rail ? sh.w : 10,
            h = rail ? sh.h : 10
          return {
            id: q.port.name,
            type: handleType(q),
            position: sides[q.side],
            x: rail ? 0 : q.x - w / 2,
            y: rail ? 0 : q.y - h / 2,
            width: w,
            height: h,
          }
        }),
        id,
        type: 'block',
        position: { x: p.x, y: p.y },
        selected: sel.has(id),
        width: sh.w,
        height: sh.h,
        zIndex: roles[id] === 'bus' ? 0 : 1,
        ariaLabel: `${block.name}, ${types[block.type]?.title ?? block.type}`,
        data: {
          block,
          def: types[block.type],
          shape: sh,
          problem: problems[full] ?? null,
          full,
          flip: !!place?.flip,
          mark: marks?.[full],
          wall: walls.has(id),
          flow: flowOf(loadFlow, full, !!place?.flip),
        },
      }
      next.set(full, { key, node })
      return node
    })
    cache.current = next
    return r
  }, [g, doc.layout, path, drag, term, types, selected, problems, shapes, roles, marks, loadFlow, walls])

  const settled = useMemo(
    () => routeAll(g, doc, path, shapes, roles, {}),
    [g, doc.layout, path, shapes, roles],
  )
  const drawn = useMemo(
    () => (Object.keys(drag).length ? routeAll(g, doc, path, shapes, roles, drag, settled) : settled),
    [settled, drag],
  )
  const edgeCache = useRef(new Map<string, WireEdge>())
  const edges = useMemo(() => {
    const sel = new Set(selectedWires),
      next = new Map<string, WireEdge>()
    const r = drawn.map((d) => {
      const w = g.wires[d.id],
        old = edgeCache.current.get(d.id),
        mark = preview?.wires[d.id],
        // a signal of several values, as far as the block at one of its ends always has that many
        several =
          d.kind === 'signal' &&
          [w.from, w.to].some((e) => (portInfo(term[join(path, e.block)], e.port)?.width ?? 0) > 1)
      if (
        old &&
        old.data!.mark === mark &&
        old.data!.several === several &&
        old.selected === sel.has(d.id) &&
        old.source === w.from.block &&
        old.target === w.to.block &&
        (old.data!.drawn === d || JSON.stringify(old.data!.drawn) === JSON.stringify(d))
      ) {
        next.set(d.id, old)
        return old
      }
      const e: WireEdge = {
        id: d.id,
        type: 'wire',
        source: w.from.block,
        target: w.to.block,
        sourceHandle: w.from.port,
        targetHandle: w.to.port,
        selected: sel.has(d.id),
        data: { drawn: d, mark, several },
      }
      next.set(d.id, e)
      return e
    })
    edgeCache.current = next
    return r
  }, [drawn, g, selectedWires, preview, term, path])

  const onNodesChange: OnNodesChange<BlockNode> = useCallback((changes) => {
    const s = useStore.getState()
    if (s.preview) return
    const move: Record<string, Pt> = {}
    let done = false,
      sel: Set<string> | null = null
    for (const c of changes) {
      if (c.type === 'position' && c.position) {
        move[c.id] = { x: Math.round(c.position.x / 10) * 10, y: Math.round(c.position.y / 10) * 10 }
        if (!c.dragging) done = true
      } else if (c.type === 'position' && c.dragging === false) done = true
      else if (c.type === 'select') {
        sel ??= new Set(s.selected)
        c.selected ? sel.add(c.id) : sel.delete(c.id)
      } else if (c.type === 'dimensions' && c.resizing !== undefined && c.dimensions) {
        const full = join(s.path, c.id),
          w = Math.round(c.dimensions.width / 20) * 20
        if (s.doc.layout[full]?.w !== w) s.commit(setPlace(s.doc, full, { w }))
      }
    }
    if (sel) s.select([...sel], s.selectedWires)
    if (Object.keys(move).length || done)
      setDrag((d) => {
        if (!done && Object.entries(move).every(([id, p]) => d[id]?.x === p.x && d[id]?.y === p.y)) return d // still on the same grid point
        const next = { ...d, ...move }
        if (!done) return next
        const real = Object.fromEntries(
          Object.entries(next).filter(([id, p]) => {
            const q = s.doc.layout[join(s.path, id)]
            return !q || q.x !== p.x || q.y !== p.y
          }),
        )
        if (Object.keys(real).length)
          queueMicrotask(() => {
            const t = useStore.getState()
            t.commit(moveBlocks(t.doc, t.path, real))
          })
        return {}
      })
  }, [])

  const latest = useRef({ shapes, at: (_: string): Pt => ({ x: 0, y: 0 }) })
  latest.current = { shapes, at: (id) => doc.layout[join(path, id)] ?? { x: 0, y: 0 } }
  useEffect(() => {
    if (!focus) return
    // Bounds come from the document: right after a model is opened React Flow has not measured it yet.
    const t = setTimeout(() => {
      const { shapes, at } = latest.current,
        ids = focus.path ? [leafOf(focus.path)] : Object.keys(shapes),
        r = box.current!.getBoundingClientRect()
      if (!ids.length || !ids.every((id) => shapes[id])) return
      const q = ids.map((id) => ({ ...at(id), ...shapes[id] })),
        pad = 30
      const x0 = Math.min(...q.map((k) => k.x)) - pad,
        x1 = Math.max(...q.map((k) => k.x + k.w)) + pad,
        y0 = Math.min(...q.map((k) => k.y)) - pad,
        y1 = Math.max(...q.map((k) => k.y + k.h)) + pad + 20
      const fit = Math.min((r.width - 20) / (x1 - x0), (r.height - 20) / (y1 - y0)),
        zoom = Math.max(0.1, focus.path ? Math.min(fit, Math.max(1, flow.getZoom())) : Math.min(fit, 1.25))
      flow.setViewport(
        { x: r.width / 2 - (zoom * (x0 + x1)) / 2, y: r.height / 2 - (zoom * (y0 + y1)) / 2, zoom },
        { duration: focus.path ? 250 : 0 },
      )
      setFar(zoom < 0.35)
    }, 40)
    return () => clearTimeout(t)
  }, [focus, flow])

  const drop = (e: React.DragEvent) => {
    const type = e.dataTransfer.getData('application/x-od-block')
    if (!type || preview) return
    e.preventDefault()
    const p = flow.screenToFlowPosition({ x: e.clientX, y: e.clientY })
    const def = types[type]
    const sh = shapeOf(def.shape, def.role, def)
    useStore.getState().add(type, p.x - sh.w / 2, p.y - sh.h / 2)
  }
  const toEnd = (c: Connection): [End, End] => [
    { block: c.source!, port: c.sourceHandle! },
    { block: c.target!, port: c.targetHandle! },
  ]
  const quickAt = (cx: number, cy: number, from?: End) => {
    const r = box.current!.getBoundingClientRect(),
      p = flow.screenToFlowPosition({ x: cx, y: cy })
    setQuick({
      x: p.x,
      y: p.y,
      sx: Math.min(cx - r.left, r.width - 280),
      sy: Math.min(cy - r.top, r.height - 260),
      from,
    })
  }
  const empty = !Object.keys(g.blocks).length
  const run = useStore(currentRun)
  return (
    <div
      className={`canvas${far ? ' far' : ''}${preview ? ' previewing' : ''}`}
      ref={box}
      onDrop={drop}
      onDragOver={(e) => {
        e.preventDefault()
        e.dataTransfer.dropEffect = 'copy'
      }}
      data-testid="canvas"
    >
      <ReactFlow<BlockNode, WireEdge>
        nodes={nodes}
        edges={edges}
        nodeTypes={nodeTypes}
        edgeTypes={edgeTypes}
        onNodesChange={onNodesChange}
        nodesDraggable={!preview}
        nodesConnectable={!preview}
        onEdgesChange={(cs) => {
          const s = useStore.getState()
          const sel = new Set(s.selectedWires)
          let hit = false
          for (const c of cs) {
            if (c.type === 'select') {
              hit = true
              c.selected ? sel.add(c.id) : sel.delete(c.id)
            }
          }
          if (hit) s.select(s.selected, [...sel])
        }}
        connectionMode={ConnectionMode.Loose}
        connectionRadius={18}
        snapToGrid
        snapGrid={[10, 10]}
        minZoom={0.1}
        maxZoom={3}
        deleteKeyCode={null}
        selectionMode={SelectionMode.Partial}
        selectionOnDrag
        panOnDrag={[1, 2]}
        panOnScroll
        zoomOnDoubleClick={false}
        disableKeyboardA11y={false}
        nodesFocusable
        edgesFocusable
        elevateNodesOnSelect={false}
        onlyRenderVisibleElements={
          !far &&
          nodes.length >
            150 /* seen from afar nearly all are visible, and checking each one costs more than drawing it */
        }
        multiSelectionKeyCode={['Shift', 'Control', 'Meta']}
        selectionKeyCode={null}
        onConnect={(c) => {
          const [a, b] = toEnd(c)
          useStore.getState().connect(a, b)
        }}
        onConnectEnd={(e, st) => {
          if (st.isValid || !st.fromNode || !st.fromHandle) return
          const pt = 'changedTouches' in e ? e.changedTouches[0] : e
          const from: End = { block: st.fromNode.id, port: st.fromHandle.id! }
          const wire = document
            .elementsFromPoint(pt.clientX, pt.clientY)
            .map((el) => el.closest('[data-wire]'))
            .find(Boolean)
          if (wire) {
            // dropping an input on a wire takes a branch from it
            const w = graphAt(useStore.getState().doc, path).wires[wire.getAttribute('data-wire')!]
            if (w) return useStore.getState().connect(from, w.from)
          }
          // dropping on a block, or anywhere along a bus, connects when only one terminal there fits
          const over = document
            .elementsFromPoint(pt.clientX, pt.clientY)
            .map((el) => el.closest('.react-flow__node')?.getAttribute('data-id'))
            .find(Boolean)
          if (over && over !== from.block) {
            const g = graphAt(useStore.getState().doc, path),
              t = term[join(path, over)]
            const fits = [...(t?.inputs ?? []), ...(t?.outputs ?? []).filter((q) => !q.probe)].filter(
              (q) => !connectionProblem(g, term, path, from, { block: over, port: q.name }),
            )
            if (fits.length === 1) useStore.getState().connect(from, { block: over, port: fits[0].name })
            else if (fits.length)
              useStore
                .getState()
                .toast(`${g.blocks[over].name} has several terminals that fit. Drop the wire on one of them.`)
            return
          }
          if ((e.target as Element)?.closest?.('.react-flow__pane')) quickAt(pt.clientX, pt.clientY, from)
        }}
        onNodeDoubleClick={(_, n) => {
          if (n.data.block.graph) useStore.getState().enter(n.data.full)
        }}
        onDoubleClick={(e) => {
          if (!preview && (e.target as Element).closest('.react-flow__pane')) quickAt(e.clientX, e.clientY)
        }}
        onPaneClick={() => {
          setQuick(null)
          useStore.getState().select([])
        }}
        onMoveStart={() => box.current?.classList.add('moving')}
        onMoveEnd={() => box.current?.classList.remove('moving')}
        proOptions={{ hideAttribution: false }}
      >
        <Background variant={BackgroundVariant.Dots} gap={20} size={1.2} />
        <Controls
          showInteractive={false}
          position="bottom-left"
          // React Flow fits only the blocks it has drawn, and of a large diagram those are the ones in view
          onFitView={() => useStore.getState().set({ focusRequest: { path: '', n: Date.now() } })}
        />
        {nodes.length > 25 && <MiniMap pannable zoomable position="bottom-right" />}
      </ReactFlow>
      {empty && !quick && (
        <div className="empty">
          <h2>{path ? 'This subsystem is empty' : 'Start with a block'}</h2>
          <p>Drag one from the palette, or double-click anywhere here and type its name.</p>
          {!path && (
            <button className="link" onClick={() => useStore.getState().set({ dialog: 'examples' })}>
              Open an example instead
            </button>
          )}
        </div>
      )}
      {run && run.status !== 'success' && <div className={`run-banner ${run.status}`}>{run.message}</div>}
      {quick && (
        <QuickAdd
          x={quick.sx}
          y={quick.sy}
          from={quick.from}
          onClose={() => setQuick(null)}
          onPick={(t) => {
            useStore.getState().add(t, quick.x, quick.y - 30, undefined, quick.from)
            setQuick(null)
            box.current?.querySelector<HTMLElement>('.react-flow')?.focus()
          }}
        />
      )}
    </div>
  )
}
