import { useEffect, useId, useMemo, useState } from 'react'
import { allTerminals, useStore } from './store'
import {
  blockAt,
  connectionProblem,
  graphAt,
  join,
  kindName,
  leafOf,
  matrixText,
  parseMatrix,
  parseVector,
  removeItems,
  setPlace,
  updateBlock,
} from './doc'
import type { Json, ParamDef, PortDef } from './types'
import { engine } from './api'

/** A text field that commits on Enter or blur and shows why a value was refused. */
export function Field({
  value,
  onCommit,
  parse,
  label,
  unit,
  testId,
  wide,
}: {
  value: string
  onCommit: (v: any) => void
  parse: (s: string) => { ok: any } | { bad: string }
  label: string
  unit?: string
  testId?: string
  wide?: boolean
}) {
  const [text, setText] = useState(value),
    [bad, setBad] = useState<string | null>(null)
  const id = useId()
  useEffect(() => {
    setText(value)
    setBad(null)
  }, [value])
  const commit = () => {
    if (text === value) {
      setBad(null)
      return
    }
    const r = parse(text)
    if ('bad' in r) setBad(r.bad)
    else {
      setBad(null)
      onCommit(r.ok)
    }
  }
  return (
    <div className={`field ${wide ? 'wide' : ''}`}>
      <label htmlFor={id}>{label}</label>
      <span className="input">
        <input
          id={id}
          data-testid={testId}
          value={text}
          spellCheck={false}
          aria-invalid={!!bad}
          onChange={(e) => setText(e.target.value)}
          onBlur={commit}
          onKeyDown={(e) => {
            if (e.key === 'Enter') commit()
            if (e.key === 'Escape') {
              setText(value)
              setBad(null)
            }
          }}
        />
        {unit && <span className="unit">{unit}</span>}
      </span>
      {bad && (
        <p className="bad" role="alert">
          {bad}
        </p>
      )}
    </div>
  )
}
export const number =
  (min?: number | null, max?: number | null, int = false) =>
  (s: string) => {
    const v = Number(s.trim().replace('−', '-'))
    if (!s.trim() || !Number.isFinite(v)) return { bad: 'Enter a number.' }
    if (int && !Number.isInteger(v)) return { bad: 'Enter a whole number.' }
    if (min != null && v < min)
      return { bad: min > 0 && min < 1e-300 ? 'Must be above 0.' : `Must be at least ${min}.` }
    if (max != null && v > max) return { bad: `Must be at most ${max}.` }
    return { ok: v }
  }
const text = (s: string) => ({ ok: s })
const names = (s: string) => ({
  ok: s
    .split(/[\s,;]+/)
    .map((q) => q.trim())
    .filter(Boolean),
})

/** A setting that is a text of several lines. */
function LongText({
  id,
  def,
  value,
  onChange,
}: {
  id: string
  def: ParamDef
  value: string
  onChange: (v: string) => void
}) {
  const [now, setNow] = useState(value)
  useEffect(() => setNow(value), [value])
  return (
    <div className="field wide" title={def.doc}>
      <label htmlFor={id}>{def.label}</label>
      <textarea
        id={id}
        data-testid={id}
        rows={Math.min(16, Math.max(4, now.split('\n').length))}
        value={now}
        spellCheck={false}
        onChange={(e) => setNow(e.target.value)}
        onBlur={() => now !== value && onChange(now)}
      />
    </div>
  )
}

function Param({ path, def, value }: { path: string; def: ParamDef; value: Json }) {
  const set = (v: Json) => useStore.getState().setParam(path, def.name, v)
  const wrapped =
    value !== null && typeof value === 'object' && !Array.isArray(value) && 'value' in value
      ? (value as { value: Json; unit: string })
      : null
  const raw = wrapped ? wrapped.value : value,
    unit = wrapped ? wrapped.unit : def.unit
  const put = (v: Json) => set(wrapped ? { value: v, unit } : v)
  const id = `param-${def.name}`
  if (def.kind === 'bool')
    return (
      <div className="field check" title={def.doc}>
        <label>
          <input type="checkbox" data-testid={id} checked={!!raw} onChange={(e) => set(e.target.checked)} />
          {def.label}
        </label>
      </div>
    )
  if (def.kind === 'enum')
    return (
      <div className="field" title={def.doc}>
        <label htmlFor={id}>{def.label}</label>
        <select id={id} data-testid={id} value={String(raw)} onChange={(e) => set(e.target.value)}>
          {def.options.map((o) => (
            <option key={o}>{o}</option>
          ))}
        </select>
      </div>
    )
  if (def.kind === 'profile') return <ProfileParam path={path} def={def} value={value} />
  if (def.kind === 'json') return <JsonParam def={def} value={value} onChange={set} path={path} />
  if (def.kind === 'string' && String(def.default).includes('\n'))
    return <LongText id={id} def={def} value={String(raw)} onChange={set} />
  const parse =
    def.kind === 'vector'
      ? (s: string) => {
          // some lists may be empty, such as a curve that is not used; their default is
          const v = !s.trim() && Array.isArray(def.default) && !def.default.length ? [] : parseVector(s)
          return v ? { ok: v } : { bad: 'Enter numbers separated by spaces.' }
        }
      : def.kind === 'matrix'
        ? (s: string) => {
            const m = parseMatrix(s)
            return m ? { ok: m } : { bad: 'Write rows separated by semicolons, for example [0 1; −1 −2].' }
          }
        : def.kind === 'string'
          ? text
          : def.kind === 'names'
            ? names
            : number(def.min, def.max, def.kind === 'int')
  const shown =
    def.kind === 'matrix'
      ? matrixText(raw)
      : Array.isArray(raw)
        ? raw.join(def.kind === 'names' ? ', ' : ' ')
        : String(raw)
  return (
    <div title={def.doc}>
      <Field
        label={def.label}
        value={shown}
        unit={unit}
        parse={parse as never}
        onCommit={put}
        testId={id}
        wide={['matrix', 'string', 'names'].includes(def.kind) || (Array.isArray(raw) && raw.length > 3)}
      />
      {(def.kind === 'real' || (def.kind === 'vector' && (!Array.isArray(raw) || raw.length === 1))) && (
        <Tuner
          value={Number(Array.isArray(raw) ? raw[0] : raw)}
          min={def.min}
          max={def.max}
          onChange={(v) => put(def.kind === 'vector' ? [v] : v)}
          label={def.label}
        />
      )}
    </div>
  )
}

/** A slider spanning a decade either side of the present value, for tuning by eye with Live on. */
function Tuner({
  value,
  min,
  max,
  onChange,
  label,
}: {
  value: number
  min: number | null
  max: number | null
  onChange: (v: number) => void
  label: string
}) {
  const live = useStore((s) => s.live)
  const [base, setBase] = useState(value)
  useEffect(() => {
    if (value === 0 ? base !== 0 : base === 0 || value / base > 10.01 || value / base < 0.0999) setBase(value)
  }, [value, base])
  if (!live || !Number.isFinite(value) || value === 0) return null
  const pos = Math.log10(Math.max(1e-300, value / (base || value)))
  return (
    <input
      type="range"
      className="tuner"
      aria-label={`Tune ${label}`}
      min={-1}
      max={1}
      step={0.01}
      value={pos}
      onChange={(e) => {
        const v = +((base || value) * 10 ** Number(e.target.value)).toPrecision(3)
        onChange(Math.min(max ?? Infinity, Math.max(min ?? -Infinity, v)))
      }}
    />
  )
}

function ProfileParam({ path, def, value }: { path: string; def: ParamDef; value: Json }) {
  const v = (value ?? {}) as Record<string, any>
  const [open, setOpen] = useState(false),
    [note, setNote] = useState<string | null>(null)
  const [opt, setOpt] = useState<Record<string, string>>({
    unit: '',
    sign: '',
    kind: '',
    missing_policy: '',
    timezone: '',
  })
  const table = v.t ? (v.t as number[]).map((t, i) => `${t}, ${v.v[i]}`).join('\n') : ''
  const [txt, setTxt] = useState(table)
  useEffect(() => setTxt(table), [table])
  const set = (p: Record<string, Json>) =>
    useStore.getState().setParam(path, def.name, {
      ...(v.t
        ? {
            t: v.t,
            v: v.v,
            unit: v.unit ?? def.unit,
            ...(v.interp ? { interp: v.interp } : {}),
            ...(v.period ? { period: v.period } : {}),
          }
        : v),
      ...p,
    })
  const commit = () => {
    const rows = txt
      .trim()
      .split('\n')
      .map((r) =>
        r
          .split(/[,;\s]+/)
          .filter(Boolean)
          .map(Number),
      )
    if (rows.some((r) => r.length !== 2 || !r.every(Number.isFinite)))
      return setNote('Write one “time, value” pair per line.')
    setNote(null)
    set({ t: rows.map((r) => r[0]), v: rows.map((r) => r[1]) })
  }
  const load = async (f: File) => {
    try {
      const r = await engine.call('profile', { text: await f.text(), options: opt })
      useStore.getState().setParam(path, def.name, { t: r.t, v: r.v, unit: r.unit, interp: r.interp })
      setNote([`${r.t.length} rows read from ${f.name}.`, ...r.notes].join(' '))
    } catch (e) {
      setNote((e as Error).message)
    }
  }
  return (
    <div className="field wide profile">
      <label>{def.label}</label>
      <div className="summary">
        {v.path
          ? `File ${v.path}`
          : `${v.t?.length ?? 0} points${v.period ? `, repeating every ${v.period} s` : ''}`}
        <button className="link" onClick={() => setOpen(!open)}>
          {open ? 'Close' : 'Edit'}
        </button>
      </div>
      {open && (
        <div className="profile-edit">
          {!v.path && (
            <>
              <textarea
                rows={8}
                aria-label="Time and value pairs"
                value={txt}
                onChange={(e) => setTxt(e.target.value)}
                onBlur={commit}
                spellCheck={false}
              />
              <Field
                label="Repeat period"
                unit="s"
                value={String(v.period ?? 0)}
                parse={number(0) as never}
                onCommit={(p) => set({ period: p })}
              />
              <div className="field">
                <label>Between points</label>
                <select value={v.interp ?? 'zoh'} onChange={(e) => set({ interp: e.target.value })}>
                  <option value="zoh">hold</option>
                  <option value="linear">interpolate</option>
                </select>
              </div>
            </>
          )}
          <details>
            <summary>Read a CSV file</summary>
            <p className="quiet">
              First column time, second column values. Lines like “# unit: kW” set the options.
            </p>
            {(
              [
                ['unit', 'Unit', ['', 'W', 'kW', 'kWh', 'Wh']],
                ['kind', 'Values are', ['', 'power', 'cumulative']],
                ['sign', 'Sign', ['', 'positive', 'negative']],
                ['missing_policy', 'Missing values', ['', 'error', 'hold', 'zero']],
                ['timezone', 'Timestamps', ['', 'UTC']],
              ] as const
            ).map(([k, l, os]) => (
              <div className="field" key={k}>
                <label>{l}</label>
                <select value={opt[k]} onChange={(e) => setOpt({ ...opt, [k]: e.target.value })}>
                  {os.map((o) => (
                    <option key={o} value={o}>
                      {o || 'from file'}
                    </option>
                  ))}
                </select>
              </div>
            ))}
            <input
              type="file"
              accept=".csv,text/csv,text/plain"
              aria-label="CSV file"
              onChange={(e) => e.target.files?.[0] && load(e.target.files[0])}
            />
          </details>
          {note && (
            <p className="quiet" role="status">
              {note}
            </p>
          )}
        </div>
      )}
    </div>
  )
}

const roles: Record<string, string[]> = { storage: ['auto', 'slow', 'fast', 'manual'], other: ['auto'] }
function JsonParam({
  def,
  value,
  onChange,
  path,
}: {
  def: ParamDef
  value: Json
  onChange: (v: Json) => void
  path: string
}) {
  const doc = useStore((s) => s.doc),
    types = useStore((s) => s.types)
  if (def.name !== 'assignments')
    return (
      <Field
        label={def.label}
        wide
        value={JSON.stringify(value)}
        onCommit={onChange}
        parse={(s) => {
          try {
            return { ok: JSON.parse(s) }
          } catch {
            return { bad: 'Not valid JSON.' }
          }
        }}
      />
    )
  const v = (value ?? {}) as Record<string, string>
  const g = graphAt(doc, path.includes('/') ? path.slice(0, path.lastIndexOf('/')) : '')
  const storage = Object.entries(g.blocks).filter(
    ([, b]) => types[b.type]?.category === 'Storage' && types[b.type]?.role === 'device',
  )
  const ids = [...new Set([...storage.map(([id]) => id), ...Object.keys(v)])]
  return (
    <div className="field wide">
      <label>{def.label}</label>
      {!ids.length && <p className="quiet">No storage branches yet.</p>}
      {ids.map((id) => {
        const b = g.blocks[id]
        return (
          <div className="assign" key={id}>
            <span className={b ? '' : 'missing'}>{b?.name ?? `${id} (removed)`}</span>
            {b ? (
              <select
                aria-label={`Role of ${b.name}`}
                value={v[id] ?? 'auto'}
                onChange={(e) => {
                  const n = { ...v }
                  if (e.target.value === 'auto') delete n[id]
                  else n[id] = e.target.value
                  onChange(n)
                }}
              >
                {roles.storage.map((r) => (
                  <option key={r}>{r}</option>
                ))}
              </select>
            ) : (
              <button
                className="link"
                onClick={() => {
                  const n = { ...v }
                  delete n[id]
                  onChange(n)
                }}
              >
                Remove
              </button>
            )}
          </div>
        )
      })}
    </div>
  )
}

function Connections({ id }: { id: string }) {
  const doc = useStore((s) => s.doc),
    path = useStore((s) => s.path),
    types = useStore((s) => s.types),
    terminals = useStore((s) => s.terminals)
  const g = graphAt(doc, path)
  const term = useMemo(() => allTerminals({ doc, path, types, terminals }), [doc, path, types, terminals])
  const t = term[join(path, id)]
  const ports = [...(t?.inputs ?? []), ...(t?.outputs ?? []).filter((p) => p.kind !== 'signal')]
  if (!ports.length) return null
  const options = (p: PortDef) =>
    Object.keys(g.blocks).flatMap((b) =>
      [...(term[join(path, b)]?.inputs ?? []), ...(term[join(path, b)]?.outputs ?? [])]
        .filter(
          (q) =>
            !connectionProblem(
              { blocks: g.blocks, wires: {} },
              term,
              path,
              { block: id, port: p.name },
              { block: b, port: q.name },
            ),
        )
        .map((q) => ({ v: `${b}.${q.name}`, l: `${g.blocks[b].name} · ${q.label || q.name}` })),
    )
  return (
    <details className="connections">
      <summary>Connections</summary>
      {ports.map((p) => {
        const ws = Object.entries(g.wires).filter(
          ([, w]) =>
            (w.to.block === id && w.to.port === p.name) ||
            (p.kind !== 'signal' && w.from.block === id && w.from.port === p.name),
        )
        const w = ws[0]?.[1],
          other = w && (w.to.block === id && w.to.port === p.name ? w.from : w.to)
        return (
          <div className="field" key={p.name}>
            <label htmlFor={`conn-${p.name}`}>{p.label || p.name}</label>
            <select
              id={`conn-${p.name}`}
              data-testid={`conn-${p.name}`}
              value={other ? `${other.block}.${other.port}` : ''}
              onChange={(e) => {
                const s = useStore.getState()
                if (!e.target.value)
                  return s.commit(
                    removeItems(
                      s.doc,
                      s.path,
                      [],
                      ws.map(([k]) => k),
                    ),
                  )
                const [b, q] = e.target.value.split('.')
                s.connect({ block: b, port: q }, { block: id, port: p.name })
              }}
            >
              <option value="">not connected</option>
              {options(p).map((o) => (
                <option key={o.v} value={o.v}>
                  {o.l}
                </option>
              ))}
            </select>
          </div>
        )
      })}
    </details>
  )
}

function RunSettings() {
  const doc = useStore((s) => s.doc),
    hello = useStore((s) => s.hello)
  const ex = doc.experiment as Record<string, any>
  const set = (p: Record<string, Json>) => {
    const s = useStore.getState()
    s.commit({ ...s.doc, experiment: { ...s.doc.experiment, ...p } })
  }
  const dispatch = ex.mode === 'dispatch',
    fixed = ['rk4', 'euler'].includes(ex.solver)
  return (
    <div className="inspector-body">
      <h2>Model</h2>
      <Field
        label="Name"
        wide
        value={doc.name}
        parse={text}
        onCommit={(name) => {
          const s = useStore.getState()
          s.commit({ ...s.doc, name })
        }}
      />
      <Field
        label="Description"
        wide
        value={doc.description}
        parse={text}
        onCommit={(description) => {
          const s = useStore.getState()
          s.commit({ ...s.doc, description })
        }}
      />
      <h2>Run settings</h2>
      <div className="field">
        <label htmlFor="mode">Level of detail</label>
        <select
          id="mode"
          data-testid="mode"
          value={ex.mode ?? 'dynamic'}
          onChange={(e) => set({ mode: e.target.value })}
        >
          <option value="dynamic">dynamics</option>
          <option value="dispatch">dispatch</option>
        </select>
      </div>
      <Field
        label="Start time"
        unit="s"
        value={String(ex.tStart ?? 0)}
        parse={number() as never}
        onCommit={(v) => set({ tStart: v })}
      />
      <Field
        label="Stop time"
        unit="s"
        value={String(ex.tStop)}
        parse={number() as never}
        onCommit={(v) => set({ tStop: v })}
        testId="tstop"
      />
      {dispatch ? (
        <>
          <Field
            label="Dispatch interval"
            unit="s"
            value={String(ex.dispatchInterval ?? 60)}
            parse={number(1e-6) as never}
            onCommit={(v) => set({ dispatchInterval: v })}
          />
          <p className="quiet">
            Energy balances per interval. Bus voltage, converter response and other fast states are not
            computed; the run lists what was left out.
          </p>
        </>
      ) : (
        <>
          <Field
            label="Record every"
            unit="s"
            value={String(ex.outputInterval)}
            parse={number(1e-12) as never}
            onCommit={(v) => set({ outputInterval: v })}
          />
          <div className="field">
            <label htmlFor="solver">Solver</label>
            <select
              id="solver"
              value={ex.solver ?? 'auto'}
              onChange={(e) =>
                set(
                  ['rk4', 'euler'].includes(e.target.value) && !ex.dt
                    ? { solver: e.target.value, dt: 0.001 }
                    : { solver: e.target.value },
                )
              }
            >
              {Object.keys(hello?.solvers ?? { [ex.solver]: 0 })
                .sort()
                .map((k) => (
                  <option key={k} value={k}>
                    {(hello?.solvers?.[k] ?? k).split(' — ')[0]}
                  </option>
                ))}
            </select>
          </div>
          <p className="quiet">{hello?.solvers?.[ex.solver ?? 'auto']?.split(' — ')[1]}</p>
          {fixed ? (
            <Field
              label="Step"
              unit="s"
              value={String(ex.dt ?? 0.001)}
              parse={number(1e-12) as never}
              onCommit={(v) => set({ dt: v })}
            />
          ) : (
            <>
              <Field
                label="Relative tolerance"
                value={String(ex.reltol)}
                parse={number(1e-14, 0.1) as never}
                onCommit={(v) => set({ reltol: v })}
              />
              <Field
                label="Absolute tolerance"
                value={String(ex.abstol)}
                parse={number(1e-16) as never}
                onCommit={(v) => set({ abstol: v })}
              />
            </>
          )}
        </>
      )}
      <Field
        label="Random seed"
        value={String(ex.seed ?? 1)}
        parse={number(0, undefined, true) as never}
        onCommit={(v) => set({ seed: v })}
      />
    </div>
  )
}

/** Pins and measured values that are drawn on the block only if they are ticked here. */
function Shown({
  title,
  ports,
  full,
  shown,
}: {
  title: string
  ports: PortDef[]
  full: string
  shown: string[]
}) {
  return (
    <details>
      <summary>{title}</summary>
      {ports.map((p) => (
        <div className="field check" key={p.name} title={p.doc}>
          <label>
            <input
              type="checkbox"
              data-testid={`show-${p.name}`}
              checked={shown.includes(p.name)}
              onChange={(e) => {
                const s = useStore.getState()
                s.commit(
                  setPlace(s.doc, full, {
                    shown: e.target.checked ? [...shown, p.name] : shown.filter((q) => q !== p.name),
                  }),
                )
              }}
            />
            {p.label}
            {p.unit && ` [${p.unit}]`}
          </label>
        </div>
      ))}
    </details>
  )
}

export function Inspector() {
  const doc = useStore((s) => s.doc),
    path = useStore((s) => s.path),
    selected = useStore((s) => s.selected),
    wires = useStore((s) => s.selectedWires),
    types = useStore((s) => s.types)
  const equations = useStore((s) => s.equations),
    diagnostics = useStore((s) => s.diagnostics),
    terminals = useStore((s) => s.terminals)
  if (selected.length > 1)
    return (
      <aside className="inspector" aria-label="Inspector">
        <div className="inspector-body">
          <h2>{selected.length} blocks</h2>
          <button onClick={() => useStore.getState().group()}>Group into subsystem</button>
          <button onClick={() => useStore.getState().duplicate()}>Duplicate</button>
          <button onClick={() => useStore.getState().removeSelected()}>Delete</button>
        </div>
      </aside>
    )
  if (!selected.length && wires.length) {
    const g = graphAt(doc, path),
      w = g.wires[wires[0]]
    return (
      <aside className="inspector" aria-label="Inspector">
        <div className="inspector-body">
          <h2>{wires.length > 1 ? `${wires.length} wires` : 'Wire'}</h2>
          {w && wires.length === 1 && (
            <>
              <p>
                {g.blocks[w.from.block]?.name} · {w.from.port} → {g.blocks[w.to.block]?.name} · {w.to.port}
              </p>
              <button
                onClick={() => {
                  const s = useStore.getState()
                  const sig = `${join(path, w.from.block)}.${w.from.port}`
                  s.set({ picked: [...new Set([...s.picked, sig])], tab: 'signals', dock: true })
                }}
              >
                Plot this signal
              </button>
            </>
          )}
          <button onClick={() => useStore.getState().removeSelected()}>Delete</button>
        </div>
      </aside>
    )
  }
  const full = selected.length ? join(path, selected[0]) : '',
    b = full ? blockAt(doc, full) : undefined
  if (!b)
    return (
      <aside className="inspector" aria-label="Inspector">
        <RunSettings />
      </aside>
    )
  const def = types[b.type],
    mine = diagnostics.filter((d) => d.block === full)
  const optional = [
    ...(terminals[full]?.inputs ?? def?.inputs ?? []),
    ...(terminals[full]?.outputs ?? def?.outputs ?? []),
  ].filter((p) => p.probe)
  const probes = optional.filter((p) => p.kind === 'signal'),
    pins = optional.filter((p) => p.kind !== 'signal')
  const shown = doc.layout[full]?.shown ?? []
  const groups = [...new Set((def?.params ?? []).map((p) => p.group))]
  return (
    <aside className="inspector" aria-label="Inspector" data-testid="inspector">
      <div className="inspector-body" key={full}>
        <Field
          label="Name"
          wide
          value={b.name}
          parse={(s) => (s.trim() ? { ok: s.trim() } : { bad: 'A block needs a name.' })}
          onCommit={(name) => {
            const s = useStore.getState()
            s.commit(updateBlock(s.doc, full, (q) => ({ ...q, name })))
          }}
          testId="block-name"
        />
        <p className="type">
          {def?.title ?? b.type}
          <code title="Persistent ID used in scripts and traces">{leafOf(full)}</code>
        </p>
        {!def && <p className="bad">This block type is not installed. Its settings are kept unchanged.</p>}
        {def?.doc && <p className="quiet">{def.doc}</p>}
        {mine.map((d, i) => (
          <div key={i} className={`diag ${d.severity}`}>
            <strong>{d.message}</strong>
            {d.hint && <p>{d.hint}</p>}
          </div>
        ))}
        {b.graph && <button onClick={() => useStore.getState().enter(full)}>Open subsystem</button>}
        {groups.map((gname) => (
          <div key={gname}>
            {gname && <h3>{gname}</h3>}
            {def!.params
              .filter((p) => p.group === gname)
              .map((p) => (
                <Param key={p.name} path={full} def={p} value={b.params?.[p.name] ?? p.default} />
              ))}
          </div>
        ))}
        <Connections id={selected[0]} />
        {pins.length > 0 && <Shown title="Single phases" ports={pins} full={full} shown={shown} />}
        {probes.length > 0 && (
          <Shown title="Measurements on the block" ports={probes} full={full} shown={shown} />
        )}
        {equations[full]?.length > 0 && (
          <>
            <h3>Equations</h3>
            <div className="equations">
              {equations[full].map((e, i) => (
                <div key={i}>{e}</div>
              ))}
            </div>
          </>
        )}
        {def?.inputs.length || def?.outputs.length ? (
          <details>
            <summary>Terminals</summary>
            <table className="mini-table">
              <tbody>
                {[...(terminals[full]?.inputs ?? []), ...(terminals[full]?.outputs ?? [])].map((p) => (
                  <tr key={p.name}>
                    <td>{p.label || p.name}</td>
                    <td>{p.width > 1 ? `${p.width} values` : kindName(p.kind)}</td>
                    <td>{p.unit}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </details>
        ) : null}
      </div>
    </aside>
  )
}
