import { useEffect, useMemo, useRef, useState } from 'react'
import { useReactFlow } from '@xyflow/react'
import { allTerminals, useStore } from './store'
import { BlockSymbol } from './Symbol'
import { connectionProblem, firstSentence, graphAt, join } from './doc'
import type { BlockType, End } from './types'

const order = [
  'Sources',
  'Math',
  'Continuous',
  'Controllers',
  'Plants',
  'Displays',
  'Machines',
  'Three-Phase',
  'Drives',
  'Vehicle',
  'Rotation',
  'Grids with phasors',
  'Microgrid',
  'Power devices',
  'Storage',
  'Supervision',
  'Discrete',
  'Nonlinear',
  'Electrical',
  'Structure',
  // the electrical library, whose blocks come from a package of its own
  'Pulses',
  'Transforms',
  'Measurements',
  'Filters',
  'Logic and time',
  'Passive parts',
  'Nonlinear parts',
  'Sources with terminals',
  'Controlled sources',
  'Valves',
  'Switches',
  'Bridges',
  'Converters',
  'Lines',
  'Transformers',
  'Loads and impedances',
  'Storage with terminals',
  'Amplifiers',
  'Logic circuits',
  'Light',
  'Motors',
  'Motion',
  'Heat',
  'Magnetism',
  'Actuators',
  'Sensors',
  'Meters',
  'Connections',
  'Circuits as blocks',
  'Protection',
  'Storage with signals',
  'Loads with signals',
  'Machines with signals',
  'Shafts and loads',
  'Machine measurements',
  'Machine control',
  'Machines for grids',
  'Networks',
  'Exciters',
  'Stabilisers',
  'Governors',
  'Control pieces',
]
export const fromLibrary = (b: BlockType) => b.type.startsWith('library.')
export function search(catalog: BlockType[], q: string): BlockType[] {
  const words = q.toLowerCase().split(/\s+/).filter(Boolean)
  const score = (b: BlockType) => {
    const t = b.title.toLowerCase(),
      all = `${t} ${b.type} ${b.category} ${b.doc}`.toLowerCase()
    if (!words.every((w) => all.includes(w))) return -1
    return (
      (t.startsWith(words[0] ?? '') ? 4 : 0) +
      (words.every((w) => t.includes(w)) ? 2 : 0) +
      (b.type.includes(words[0] ?? '') ? 1 : 0) +
      // of two with the same name, such as "Battery", the one that can be wired into a circuit comes first
      (b.role === 'part' ? 0.5 : 0)
    )
  }
  return catalog
    .map((b) => [score(b), b] as const)
    .filter(([s]) => s >= 0)
    .sort((a, b) => b[0] - a[0] || a[1].title.length - b[1].title.length)
    .map(([, b]) => b)
}

/** What the library shows for blocks whose symbol on the diagram depends on a setting. */
const sample: Record<string, string> = {
  'control.gain': 'K',
  'control.constant': '1',
  'control.expression': 'ƒ(u)',
  'control.math': '√u',
  'control.compare': 'a > b',
  'control.logic': 'AND',
  'control.minmax': 'min',
  'control.product': '×',
  'control.sum': '+',
  'control.terminator': '⊣',
  'core.inport': 'In',
  'core.outport': 'Out',
  'core.note': 'Text',
  'microgrid.bus': 'DC',
}
const inLibrary = (b: BlockType) =>
  sample[b.type]
    ? 'text:' + sample[b.type]
    : b.symbol.startsWith('value:')
      ? 'text:' + b.title
      : b.shape === 'bar'
        ? 'text:'
        : b.symbol === 'tf'
          ? 'frac:b|s+a'
          : b.symbol === 'tfz'
            ? 'frac:b|z+a'
            : b.symbol

export function Palette() {
  const catalog = useStore((s) => s.catalog),
    state = useStore((s) => s.engine)
  const [q, setQ] = useState('')
  const [toggled, setToggled] = useState<Record<string, boolean>>({})
  const flow = useReactFlow()
  const groups = useMemo(() => {
    const m = new Map<string, BlockType[]>()
    for (const b of q ? search(catalog, q) : catalog)
      m.set(q ? 'Results' : b.category, [...(m.get(q ? 'Results' : b.category) ?? []), b])
    // the library comes last and in one piece, also with groups that this list does not know yet
    const rank = ([c, list]: [string, BlockType[]]) =>
      (order.indexOf(c) + 1 || 99) + (list.every(fromLibrary) ? 100 : 0)
    return [...m].sort((a, b) => rank(a) - rank(b))
  }, [catalog, q])
  const library = (list: BlockType[]) => !q && list.every(fromLibrary)
  const isClosed = (name: string, list: BlockType[]) =>
    toggled[name] ?? (library(list) || ['Discrete', 'Nonlinear', 'Electrical', 'Structure'].includes(name))
  const place = (t: string) => {
    const r = document.querySelector('.canvas')!.getBoundingClientRect()
    const p = flow.screenToFlowPosition({ x: r.left + r.width / 2, y: r.top + r.height / 2 })
    const s = useStore.getState(),
      used = new Set(
        Object.keys(graphAt(s.doc, s.path).blocks).map((id) => {
          const l = s.doc.layout[join(s.path, id)]
          return `${l?.x},${l?.y}`
        }),
      )
    let [x, y] = [Math.round(p.x / 10) * 10, Math.round(p.y / 10) * 10]
    while (used.has(`${x},${y}`)) {
      x += 30
      y += 30
    }
    s.add(t, x, y)
  }
  return (
    <aside className="palette" aria-label="Block palette">
      <h2>Library</h2>
      <input
        type="search"
        id="palette-search"
        placeholder="Find a block  ( / )"
        value={q}
        onChange={(e) => setQ(e.target.value)}
        aria-label="Find a block"
        onKeyDown={(e) => {
          if (e.key === 'Enter' && groups[0]?.[1][0]) place(groups[0][1][0].type)
          if (e.key === 'Escape') {
            setQ('')
            e.currentTarget.blur()
          }
        }}
      />
      <div className="palette-list">
        {!catalog.length && (
          <p className="quiet">{state === 'ready' ? 'Loading blocks…' : 'Starting the engine…'}</p>
        )}
        {catalog.length > 0 && !groups.length && <p className="quiet">No block matches “{q}”.</p>}
        {groups.map(([name, list], i) => (
          <section key={name}>
            {library(list) && !(i > 0 && library(groups[i - 1][1])) && (
              <h3 className="library">Electrical library</h3>
            )}
            <button
              className="group"
              aria-expanded={!isClosed(name, list)}
              onClick={() => setToggled({ ...toggled, [name]: !isClosed(name, list) })}
            >
              <span className="chev" />
              {name}
            </button>
            {!isClosed(name, list) && (
              <div className={q ? 'items found' : 'items'}>
                {list.map((b) => (
                  <button
                    key={b.type}
                    className="item"
                    draggable
                    data-type={b.type}
                    title={b.doc}
                    onDragStart={(e) => {
                      e.dataTransfer.setData('application/x-od-block', b.type)
                      e.dataTransfer.effectAllowed = 'copy'
                    }}
                    onClick={(e) => {
                      if (e.detail === 0) place(b.type)
                    }}
                    onDoubleClick={() => place(b.type)}
                  >
                    <span
                      className={`mini shape-${b.shape}${[...b.inputs, ...b.outputs].some((p) => p.kind === 'ac') ? ' dom-ac' : [...b.inputs, ...b.outputs].some((p) => p.kind === 'shaft') ? ' dom-shaft' : b.role === 'device' ? ' dom-power' : ''}`}
                    >
                      {b.shape === 'gain' && (
                        <svg className="outline" viewBox="0 0 60 60" preserveAspectRatio="none">
                          <path d="M4 2l52 28L4 58z" />
                        </svg>
                      )}
                      <BlockSymbol
                        block={{ type: b.type, version: 1, name: '' }}
                        def={{ ...b, symbol: inLibrary(b) }}
                      />
                    </span>
                    <span>
                      {b.title}
                      {q && (
                        <>
                          <small className="where">{b.category}</small>
                          <small>{firstSentence(b.doc)}</small>
                        </>
                      )}
                    </span>
                    {b.origin !== 'OpenDynamics' && (
                      <span className="origin" title={`Provided by ${b.origin}`}>
                        ext
                      </span>
                    )}
                  </button>
                ))}
              </div>
            )}
          </section>
        ))}
      </div>
    </aside>
  )
}

export function QuickAdd({
  x,
  y,
  from,
  onPick,
  onClose,
}: {
  x: number
  y: number
  from?: End
  onPick: (t: string) => void
  onClose: () => void
}) {
  const catalog = useStore((s) => s.catalog)
  const [q, setQ] = useState(''),
    [i, setI] = useState(0)
  const input = useRef<HTMLInputElement>(null)
  useEffect(() => input.current?.focus(), [])
  const list = useMemo(() => {
    const s = useStore.getState()
    const fits = (b: BlockType) => {
      if (!from) return true
      const g = graphAt(s.doc, s.path),
        term = { ...allTerminals(s), [join(s.path, '__new')]: b }
      return [...b.inputs, ...b.outputs].some(
        (p) => !connectionProblem(g, term, s.path, from, { block: '__new', port: p.name }),
      )
    }
    return search(catalog.filter(fits), q).slice(0, 8)
  }, [catalog, q, from])
  return (
    <div className="quick" style={{ left: x, top: y }} role="dialog" aria-label="Add a block">
      <input
        ref={input}
        value={q}
        placeholder={from ? 'Connect to a new…' : 'Add a block…'}
        onChange={(e) => {
          setQ(e.target.value)
          setI(0)
        }}
        aria-label="Add a block"
        onKeyDown={(e) => {
          if (e.key === 'Escape') onClose()
          else if (e.key === 'ArrowDown') {
            e.preventDefault()
            setI(Math.min(i + 1, list.length - 1))
          } else if (e.key === 'ArrowUp') {
            e.preventDefault()
            setI(Math.max(i - 1, 0))
          } else if (e.key === 'Enter' && list[i]) onPick(list[i].type)
        }}
      />
      <ul>
        {list.map((b, k) => (
          <li key={b.type}>
            <button
              className={k === i ? 'on' : ''}
              onMouseEnter={() => setI(k)}
              onClick={() => onPick(b.type)}
            >
              {b.title}
              <small>{b.category}</small>
              <small className="says">{firstSentence(b.doc)}</small>
            </button>
          </li>
        ))}
      </ul>
    </div>
  )
}
