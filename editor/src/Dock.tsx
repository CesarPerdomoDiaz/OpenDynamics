import { useEffect, useMemo, useState } from 'react'
import { currentRun, useStore, type Tab } from './store'
import { blockAt, formatNumber, graphAt, join, mathKey, parentOf } from './doc'
import { linesFor, TimePlot, type Range } from './Plot'
import { engine } from './api'
import { AnalysisPanel } from './Analysis'
import { EnergyPanel } from './Energy'
import { ChecksPanel } from './Checks'
import { ExplorePanel } from './Explore'
import { checkKey } from './demands'
import type { Doc, Run, Signal } from './types'

export function download(name: string, text: string, type = 'text/plain') {
  const a = document.createElement('a')
  a.href = URL.createObjectURL(new Blob([text], { type }))
  a.download = name
  a.click()
  setTimeout(() => URL.revokeObjectURL(a.href), 1000)
}

function Plots({ runs, names, height }: { runs: Run[]; names: string[]; height: number }) {
  const theme = useStore((s) => s.theme)
  const asked = useStore((s) => s.plotRange),
    [range, setRange] = useState<Range | null>(asked)
  useEffect(() => {
    if (asked) setRange(asked)
  }, [asked])
  const groups = useMemo(() => {
    const m = new Map<string, string[]>()
    for (const n of names) {
      const sig = runs.map((r) => r.signals.find((s) => s.name === n)).find(Boolean)
      if (sig) m.set(sig.unit, [...(m.get(sig.unit) ?? []), n])
    }
    return [...m.values()]
  }, [runs, names])
  const h = groups.length > 1 ? Math.max(130, (height - 24 * groups.length) / groups.length) : height
  return (
    <>
      {range && (
        <div className="zoombar">
          Showing {formatNumber(range.a, 4)}–{formatNumber(range.b, 4)} s{' '}
          <button className="link" onClick={() => setRange(null)}>
            Show all
          </button>
        </div>
      )}
      {groups.map((g) => (
        <TimePlot
          key={g.join()}
          lines={linesFor(runs, g, theme, names)}
          range={range}
          onRange={setRange}
          height={h}
          title={
            g.length === 1
              ? (runs.at(-1)?.signals.find((s) => s.name === g[0])?.label ?? g[0])
              : runs.at(-1)?.signals.find((s) => s.name === g[0])?.unit
                ? 'Signals'
                : undefined
          }
        />
      ))}
    </>
  )
}

function useHeight() {
  const [h, setH] = useState(() => Number(localStorage.getItem('od-dock') ?? 300))
  const start = (e: React.PointerEvent) => {
    const y = e.clientY,
      h0 = h
    const move = (m: PointerEvent) => {
      const v = Math.max(140, Math.min(window.innerHeight - 220, h0 + y - m.clientY))
      setH(v)
      localStorage.setItem('od-dock', String(v))
    }
    const up = () => {
      removeEventListener('pointermove', move)
      removeEventListener('pointerup', up)
    }
    addEventListener('pointermove', move)
    addEventListener('pointerup', up)
  }
  return [h, start] as const
}

function RunStrip() {
  const runs = useStore((s) => s.runs),
    cur = useStore((s) => s.current)
  if (!runs.length) return null
  return (
    <div className="runs" role="group" aria-label="Runs">
      {runs.map((r) => (
        <span key={r.runId} className={`run-chip ${r.runId === cur ? 'current' : ''}`} data-testid="run-chip">
          <input
            aria-label="Run label"
            value={r.label}
            size={Math.max(5, r.label.length)}
            onChange={(e) => useStore.getState().renameRun(r.runId, e.target.value)}
          />
          <label title="Keep this run on the plots when you run again">
            <input
              type="checkbox"
              data-testid="keep-run"
              checked={r.pinned}
              onChange={(e) => useStore.getState().pin(r.runId, e.target.checked)}
            />
            Keep
          </label>
        </span>
      ))}
    </div>
  )
}

function Scopes({ height }: { height: number }) {
  const doc = useStore((s) => s.doc),
    runs = useStore((s) => s.runs),
    selected = useStore((s) => s.selected),
    path = useStore((s) => s.path)
  const run = useStore(currentRun)
  const scopes: Record<string, string[]> = run?.meta.scopes ?? {}
  // as on the canvas, from top to bottom and then from left to right
  const at = (s: string) => doc.layout[s] ?? { x: 0, y: 0 }
  const ids = Object.keys(scopes).sort(
    (a, b) => parentOf(a).localeCompare(parentOf(b)) || at(a).y - at(b).y || at(a).x - at(b).x,
  )
  const [pick, setPick] = useState<string | null>(null)
  const sel = selected.length === 1 ? join(path, selected[0]) : ''
  useEffect(() => {
    if (scopes[sel]) setPick(sel)
  }, [sel])
  const id = pick && scopes[pick] ? pick : ids[0]
  // the outputs of the selected block, those first that are not measured inside
  const given = (run?.signals ?? [])
    .filter((s) => sel && s.name.startsWith(sel + '.'))
    .sort((a, b) => Number(a.probe) - Number(b.probe))
    .slice(0, 8)
    .map((s) => s.name)
  if (!run)
    return (
      <div className="blank">
        <p>Run the model to see its scopes here.</p>
        <p className="quiet">
          Ctrl + Enter runs it. Drag across a plot to zoom, double-click to zoom out, click to place marker A
          and Shift-click for B.
        </p>
      </div>
    )
  if (!ids.length)
    return (
      <div className="blank">
        <p>This diagram has no scope.</p>
        <p className="quiet">
          Add a Scope block, pick any signal in the Signals tab, or select a block to plot what it gives.
        </p>
        {given.length > 0 && (
          <button
            data-testid="plot-selected"
            onClick={() => useStore.getState().set({ picked: given, tab: 'signals' })}
          >
            Plot {blockAt(doc, sel)?.name ?? sel}
          </button>
        )}
      </div>
    )
  return (
    <div className="scopes">
      {ids.length > 1 && (
        <div className="subtabs" role="tablist">
          {ids.map((s) => (
            <button key={s} role="tab" aria-selected={s === id} onClick={() => setPick(s)}>
              {blockAt(doc, s)?.name ?? s}
            </button>
          ))}
        </div>
      )}
      {scopes[id].length ? (
        <Plots runs={runs} names={scopes[id]} height={height - (ids.length > 1 ? 74 : 44)} />
      ) : (
        <p className="blank">Nothing is connected to this scope.</p>
      )}
    </div>
  )
}

function Signals({ height }: { height: number }) {
  const runs = useStore((s) => s.runs),
    picked = useStore((s) => s.picked),
    run = useStore(currentRun)
  const [q, setQ] = useState('')
  if (!run)
    return (
      <div className="blank">
        <p>Run the model to browse every recorded signal.</p>
      </div>
    )
  const list = run.signals
    .filter((s) => `${s.label} ${s.name}`.toLowerCase().includes(q.toLowerCase()))
    .slice(0, 300)
  const toggle = (s: Signal) =>
    useStore.getState().set({
      picked: picked.includes(s.name) ? picked.filter((p) => p !== s.name) : [...picked, s.name].slice(-8),
    })
  return (
    <div className="signals">
      <div className="signal-list">
        <input
          type="search"
          placeholder="Find a signal"
          aria-label="Find a signal"
          value={q}
          onChange={(e) => setQ(e.target.value)}
        />
        <ul>
          {list.map((s) => (
            <li key={s.name}>
              <label>
                <input type="checkbox" checked={picked.includes(s.name)} onChange={() => toggle(s)} />
                {s.label}
                <span className="quiet">
                  {' '}
                  {s.unit}
                  {s.discrete ? ' · sampled' : ''}
                </span>
              </label>
            </li>
          ))}
        </ul>
      </div>
      <div className="signal-plots">
        {picked.length ? (
          <Plots runs={runs} names={picked} height={height - 44} />
        ) : (
          <p className="blank quiet">Tick up to eight signals to plot them.</p>
        )}
      </div>
    </div>
  )
}

/** "Automatic: Tsit5, from 0.0012 s Rodas5P" */
function usedSolvers(m: Record<string, any>) {
  if (m.solver !== 'auto' || !m.solvers) return String(m.solver)
  const parts = m.solvers.map((q: { from: number; name: string }, i: number) =>
    i ? `from ${formatNumber(q.from)} s ${q.name}` : q.name,
  )
  return `automatic: ${parts.length > 5 ? [...parts.slice(0, 5), '…'].join(', ') : parts.join(', ')}`
}

export function Problems() {
  const list = useStore((s) => s.diagnostics),
    doc = useStore((s) => s.doc)
  if (!list.length)
    return (
      <div className="blank">
        <p>
          {Object.keys(doc.blocks).length
            ? 'No problems. The model is ready to run.'
            : 'Nothing to check yet.'}
        </p>
      </div>
    )
  const nm = (p: string) => blockAt(doc, p)?.name ?? p
  return (
    <ul className="problems" data-testid="problems">
      {list.map((d, i) => (
        <li key={i} className={d.severity}>
          <span className={`tag ${d.severity}`}>{d.severity}</span>
          <div>
            <p>{d.message}</p>
            {d.hint && <p className="quiet">{d.hint}</p>}
            {d.code === 'no-reference' && (
              <button onClick={() => useStore.getState().addGround(d.block)}>Add a Ground</button>
            )}
            {[...new Set([d.block, ...d.related])].filter(Boolean).map((b) => (
              <button key={b} className="link" onClick={() => useStore.getState().locate(b)}>
                {nm(b)}
              </button>
            ))}
          </div>
        </li>
      ))}
    </ul>
  )
}

function allBlocks(doc: Doc, path = ''): [string, string][] {
  return Object.entries(graphAt(doc, path).blocks).flatMap(([id, b]) => {
    const p = join(path, id)
    return [[p, b.name] as [string, string], ...(b.graph ? allBlocks(doc, p) : [])]
  })
}
function Equations() {
  const eq = useStore((s) => s.equations),
    doc = useStore((s) => s.doc),
    rev = useStore((s) => s.revision),
    file = useStore((s) => s.file)
  const selected = useStore((s) => s.selected),
    path = useStore((s) => s.path)
  const [code, setCode] = useState<
    | { lines: { code: string; block: string }[]; parameters: { name: string; value: number }[] }
    | string
    | null
  >(null)
  useEffect(() => {
    let on = true
    engine
      .call('code', { model: doc, file })
      .then((c) => on && setCode(c))
      .catch((e) => on && setCode((e as Error).message))
    return () => {
      on = false
    }
  }, [rev])
  const sel = new Set(selected.map((s) => join(path, s)))
  return (
    <div className="equations-panel">
      <section>
        <h3>Model equations</h3>
        {allBlocks(doc)
          .filter(([p]) => eq[p]?.length)
          .map(([p, n]) => (
            <div key={p} className={`eq-row ${sel.has(p) ? 'on' : ''}`}>
              <button className="link" onClick={() => useStore.getState().locate(p)}>
                {n}
              </button>
              <div className="equations">
                {eq[p].map((e, i) => (
                  <div key={i}>{e}</div>
                ))}
              </div>
            </div>
          ))}
      </section>
      <section>
        <h3>Generated Julia</h3>
        {typeof code === 'string' ? (
          <p className="quiet">{code}</p>
        ) : (
          code && (
            <pre className="code">
              {code.lines.map((l, i) => (
                <button
                  key={i}
                  className={sel.has(l.block) ? 'on' : ''}
                  onClick={() => l.block && useStore.getState().locate(l.block)}
                >
                  {l.code}
                </button>
              ))}
            </pre>
          )
        )}
        <button
          onClick={async () => {
            try {
              download(`${doc.id}.jl`, await engine.call('julia', { model: doc, file }))
            } catch (e) {
              useStore.getState().toast((e as Error).message, 'error')
            }
          }}
        >
          Export Julia script
        </button>
        <p className="quiet">
          The script rebuilds and runs this model without the editor. Changes made in the script do not come
          back into the diagram.
        </p>
      </section>
    </div>
  )
}

function Details() {
  const run = useStore(currentRun),
    doc = useStore((s) => s.doc)
  if (!run)
    return (
      <div className="blank">
        <p>Run the model to see how the run went.</p>
      </div>
    )
  const m = run.meta
  const rows: [string, string][] = [
    ['Status', run.status + (run.message ? ` — ${run.message}` : '')],
    [
      'Solver',
      `${usedSolvers(m)}${m.dt ? `, step ${m.dt} s` : m.reltol ? `, tolerance ${m.reltol} / ${m.abstol}` : ''}`,
    ],
    [
      'Steps',
      m.accepted != null
        ? `${m.accepted} accepted, ${m.rejected} rejected, ${m.rhsCalls} evaluations`
        : String(m.steps ?? '–'),
    ],
    ['Samples', `${run.samples} instants × ${run.signals.length} signals`],
    [
      'Clock ticks',
      (m.clocks ?? []).map((c: any, i: number) => `${formatNumber(c.period)} s: ${m.ticks[i]}`).join('; ') ||
        'none',
    ],
    ['Compile', m.structuralCacheHit ? 'reused' : `${formatNumber((m.compileSeconds ?? 0) * 1e3, 3)} ms`],
    ['Simulate', `${formatNumber((m.runSeconds ?? 0) * 1e3, 3)} ms`],
    ['Edit to result', `${formatNumber(run.elapsed, 3)} ms`],
    ['Seed', String(m.seed)],
    ['Model digest', String(m.modelDigest).slice(0, 16)],
    [
      'Versions',
      Object.entries(m.versions ?? {})
        .map(([k, v]) => `${k} ${v}`)
        .join(', '),
    ],
  ]
  if (m.discarded) rows.push(['Left out at this level', m.discarded.join('; ')])
  if (m.switchings && Object.keys(m.switchings).length)
    rows.push([
      'Switchings, counted',
      Object.entries(m.switchings as Record<string, number>)
        .map(([k, n]) => {
          const [made, path] = k.split('#') // a circuit is named after one of its blocks
          const name = blockAt(doc, path ?? made)?.name ?? k
          return `${path ? 'Circuit of ' : ''}${name}: ${n.toLocaleString('en')}`
        })
        .join('; '),
    ])
  return (
    <div className="details">
      <table className="mini-table">
        <tbody>
          {rows.map(([k, v]) => (
            <tr key={k}>
              <th scope="row">{k}</th>
              <td>{v}</td>
            </tr>
          ))}
        </tbody>
      </table>
      <div>
        <div className="row">
          <h3>Events ({run.eventCount})</h3>
          <button
            onClick={async () =>
              download(`${doc.id}.csv`, await engine.call('csv', { runId: run.runId }), 'text/csv')
            }
            data-testid="export-csv"
          >
            Export CSV
          </button>
        </div>
        {run.warnings.map((w, i) => (
          <p key={i} className="quiet">
            {w}
          </p>
        ))}
        <table className="mini-table">
          <tbody>
            {run.events.slice(0, 200).map((e, i) => (
              <tr key={i}>
                <td>{formatNumber(e.t, 7)} s</td>
                <td>
                  <button className="link" onClick={() => useStore.getState().locate(e.block)}>
                    {blockAt(doc, e.block)?.name ?? e.block}
                  </button>
                </td>
                <td>{e.message}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  )
}

const tabs: [Tab, string][] = [
  ['scopes', 'Scopes'],
  ['signals', 'Signals'],
  ['checks', 'Checks'],
  ['explore', 'Explore'],
  ['problems', 'Problems'],
  ['equations', 'Equations'],
  ['analysis', 'Linear analysis'],
  ['energy', 'Energy'],
  ['runs', 'Run details'],
]
export function Dock() {
  const tab = useStore((s) => s.tab),
    open = useStore((s) => s.dock),
    diags = useStore((s) => s.diagnostics),
    doc = useStore((s) => s.doc),
    run = useStore(currentRun)
  const [h, start] = useHeight()
  const errors = diags.filter((d) => d.severity === 'error').length,
    ver = useStore((s) => s.verification)
  const failing = useMemo(
    () =>
      ver && ver.key === mathKey(doc) + checkKey(doc)
        ? ver.result.checks.filter((c) => c.status !== 'passed').length
        : 0,
    [ver, doc],
  )
  const stale = useMemo(() => !!run && !run.variant && run.mathKey !== mathKey(doc), [run, doc])
  return (
    <section
      className={`dock ${open ? '' : 'closed'}`}
      style={open ? { height: h } : undefined}
      aria-label="Results"
    >
      <div className="grip" onPointerDown={start} role="separator" aria-orientation="horizontal" />
      <div className="tabs" role="tablist">
        {tabs.map(([t, l]) => (
          <button
            key={t}
            role="tab"
            aria-selected={open && tab === t}
            data-testid={`tab-${t}`}
            onClick={() =>
              useStore.getState().set(open && tab === t ? { dock: false } : { tab: t, dock: true })
            }
          >
            {l}
            {t === 'problems' && errors > 0 && <span className="count">{errors}</span>}
            {t === 'checks' && failing > 0 && <span className="count">{failing}</span>}
          </button>
        ))}
        <span className="spacer" />
        <RunStrip />
        {stale && (
          <span className="stale" data-testid="stale">
            Results are from before your last change
          </span>
        )}
      </div>
      {open && (
        <div
          className={`dock-body ${stale && ['scopes', 'signals', 'energy', 'runs'].includes(tab) ? 'is-stale' : ''}`}
          role="tabpanel"
        >
          {tab === 'scopes' && <Scopes height={h - 40} />}
          {tab === 'signals' && <Signals height={h - 40} />}
          {tab === 'checks' && <ChecksPanel />}
          {tab === 'explore' && <ExplorePanel height={h - 40} />}
          {tab === 'problems' && <Problems />}
          {tab === 'equations' && <Equations />}
          {tab === 'analysis' && <AnalysisPanel height={h - 40} />}
          {tab === 'energy' && <EnergyPanel />}
          {tab === 'runs' && <Details />}
        </div>
      )}
    </section>
  )
}
