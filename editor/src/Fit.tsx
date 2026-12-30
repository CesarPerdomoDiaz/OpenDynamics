// Fit the model to a recording: choose a file, say which column shows which signal and what may change.
import { useEffect, useState } from 'react'
import { useStore } from './store'
import { formatNumber, mathKey } from './doc'
import { checkKey } from './demands'
import { Mark, useSignals } from './Checks'
import { Field, number } from './Inspector'
import { engine } from './api'
import { apply, around, ticks, useScalars } from './scalars'

interface Setup {
  doc: string
  name: string
  text: string
  columns: { name: string; unit: string; points: number }[]
  from: number
  to: number
  signals: Record<string, string>
  noise: Record<string, number>
  free: Record<string, [number, number]>
  each: boolean
}
interface TraceSet {
  column: string
  unit: string
  t: number[]
  measured: number[]
  before: number[] | null
  after: number[] | null
}
interface Fitted {
  status: 'fitted' | 'undetermined' | 'unexplained' | 'no-run' | 'cancelled'
  message: string
  set: Record<string, number>
  start: Record<string, number>
  uncertainty: Record<string, number | null>
  notes: string[]
  evaluations: number
  columns: {
    column: string
    signal: string
    unit: string
    points: number
    rms: number
    rmsBefore: number | null
    noise: number | null
    explained: boolean
  }[]
  ranking?: {
    parameter: string
    value: number
    start: number
    unit: string
    uncertainty: number | null
    misfit: number
    behind: number
    explained: boolean
  }[]
  traces: TraceSet[]
}
// The setting outlives the panel, so that a look at another tab does not lose the file.
let kept: { setup: Setup | null; res: { key: string; r: Fitted } | null } = { setup: null, res: null }

/** Measured points with the model before and after. */
function Overlay({ q }: { q: TraceSet }) {
  const [hover, setHover] = useState<number | null>(null),
    w = 560,
    h = 230,
    L = 58,
    B = 32,
    n = q.t.length
  const all = [q.measured, q.before, q.after].flatMap((v) => v ?? []).filter(Number.isFinite),
    lo = Math.min(...all),
    hi = Math.max(...all),
    pad = (hi - lo || Math.abs(hi) || 1) * 0.06
  const X = (t: number) => L + ((t - q.t[0]) / (q.t[n - 1] - q.t[0] || 1)) * (w - L - 12),
    Y = (v: number) => 8 + (1 - (v - lo + pad) / (hi - lo + 2 * pad)) * (h - 8 - B)
  const line = (v: number[]) =>
    v.map((y, i) => `${i ? 'L' : 'M'}${X(q.t[i]).toFixed(1)} ${Y(y).toFixed(1)}`).join('')
  const u = q.unit && q.unit !== '1' ? ` ${q.unit}` : ''
  return (
    <figure className="plot">
      <div className="legend">
        <span>
          <svg width="16" height="8">
            <circle className="measured" cx="8" cy="4" r="2.500" />
          </svg>
          measured
        </span>
        {q.before && (
          <span>
            <svg width="22" height="8">
              <line className="before" x1="0" x2="22" y1="4" y2="4" />
            </svg>
            model as drawn
          </span>
        )}
        <span>
          <svg width="22" height="8">
            <line className="after" x1="0" x2="22" y1="4" y2="4" />
          </svg>
          fitted model
        </span>
      </div>
      <svg
        className="chart fit-chart"
        viewBox={`0 0 ${w} ${h}`}
        width="100%"
        role="img"
        aria-label={`${q.column}: measured, model as drawn and fitted model`}
        onMouseLeave={() => setHover(null)}
        onMouseMove={(e) => {
          const b = e.currentTarget.getBoundingClientRect(),
            p = ((e.clientX - b.left) / b.width) * w
          let m = 0
          for (let i = 1; i < n; i++) if (Math.abs(X(q.t[i]) - p) < Math.abs(X(q.t[m]) - p)) m = i
          setHover(m)
        }}
      >
        {ticks(lo - pad, hi + pad).map((t) => (
          <g key={t}>
            <line className="grid" x1={L} x2={w - 12} y1={Y(t)} y2={Y(t)} />
            <text x={L - 6} y={Y(t) + 4} textAnchor="end">
              {formatNumber(t, 4)}
            </text>
          </g>
        ))}
        {ticks(q.t[0], q.t[n - 1]).map((t) => (
          <text key={t} x={X(t)} y={h - 15} textAnchor="middle">
            {formatNumber(t, 4)}
          </text>
        ))}
        <text x={(L + w) / 2} y={h - 2} textAnchor="middle">
          time [s]
        </text>
        <path
          className="measured"
          d={q.measured.map((v, i) => `M${X(q.t[i]).toFixed(1)} ${Y(v).toFixed(1)}h0`).join('')}
        />
        {q.before && <path className="before" d={line(q.before)} />}
        {q.after && <path className="after" d={line(q.after)} />}
        {hover != null && <line className="axis" x1={X(q.t[hover])} x2={X(q.t[hover])} y1={8} y2={h - B} />}
      </svg>
      <figcaption className="quiet">
        {hover == null
          ? `${q.column}${u && ` in${u}`}`
          : `t = ${formatNumber(q.t[hover], 4)} s: measured ${formatNumber(q.measured[hover], 4)}${q.before ? `, as drawn ${formatNumber(q.before[hover], 4)}` : ''}${q.after ? `, fitted ${formatNumber(q.after[hover], 4)}` : ''}${u}`}
      </figcaption>
    </figure>
  )
}

const headline = (r: Fitted) =>
  r.ranking
    ? {
        fitted: `One change explains the data: ${r.ranking[0].parameter}`,
        undetermined: 'Several single changes explain the data equally well',
        unexplained: 'No single change explains the data',
        'no-run': 'The model did not run with any of the values tried',
        cancelled: '',
      }[r.status]
    : {
        fitted: 'With these values the model explains the data',
        undetermined: 'The data do not determine these values',
        unexplained: 'The best values found do not explain the data',
        'no-run': 'The model did not run with any of the values tried',
        cancelled: '',
      }[r.status]
const pm = (v: number, h: number | null | undefined) =>
  `${formatNumber(v)}${h == null ? '' : ` ± ${formatNumber(h, 2)}`}`

function Result({ r, changed }: { r: Fitted; changed: boolean }) {
  const [k, setK] = useState(0),
    t = r.traces?.[Math.min(k, r.traces.length - 1)]
  return (
    <div className="tuned">
      {changed && <p className="stale">The model has changed since this fit.</p>}
      <p
        className={`verdict ${r.status === 'fitted' ? 'passed' : r.status === 'undetermined' ? 'inconclusive' : 'failed'}`}
        data-testid="fitted"
      >
        {headline(r)}
      </p>
      {r.status === 'no-run' ? (
        <p>{r.message}</p>
      ) : (
        <div className="fit-result">
          <div>
            {r.ranking ? (
              <table className="mini-table compare">
                <thead>
                  <tr>
                    <th>Changed alone</th>
                    <th>Now</th>
                    <th>Fitted</th>
                    <th>Remaining difference</th>
                  </tr>
                </thead>
                <tbody>
                  {r.ranking.slice(0, 8).map((q) => (
                    <tr key={q.parameter}>
                      <td>
                        <Mark status={q.explained ? 'passed' : 'failed'} /> {q.parameter}
                      </td>
                      <td className="num">{formatNumber(q.start, 4)}</td>
                      <td className="num">
                        {pm(q.value, q.uncertainty)}
                        {q.unit && q.unit !== '1' && ` ${q.unit}`}
                      </td>
                      <td className="num">{formatNumber(q.misfit, 3)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            ) : (
              <table className="mini-table compare">
                <thead>
                  <tr>
                    <th />
                    <th>Now</th>
                    <th>Fitted</th>
                  </tr>
                </thead>
                <tbody>
                  {Object.entries(r.set).map(([p, v]) => (
                    <tr key={p}>
                      <td>{p}</td>
                      <td className="num">{formatNumber(r.start[p], 4)}</td>
                      <td className="num">
                        {r.uncertainty[p] == null
                          ? `${formatNumber(v)}, not determined`
                          : pm(v, r.uncertainty[p])}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            )}
            {r.ranking && (
              <p className="quiet">
                Remaining difference{' '}
                {r.columns[0]?.noise != null
                  ? 'in multiples of the noise: about 1 is explained'
                  : 'as a share of how much the signals vary'}
                .
              </p>
            )}
          </div>
          <div>
            {r.traces?.length > 1 && (
              <div className="subtabs" role="tablist">
                {r.traces.map((q, i) => (
                  <button key={q.column} role="tab" aria-selected={i === k} onClick={() => setK(i)}>
                    {q.column}
                  </button>
                ))}
              </div>
            )}
            {t && <Overlay q={t} />}
          </div>
          <div>
            <table className="mini-table compare">
              <thead>
                <tr>
                  <th>Difference (RMS)</th>
                  <th>As drawn</th>
                  <th>Fitted</th>
                  {r.columns.some((c) => c.noise != null) && <th>Noise</th>}
                </tr>
              </thead>
              <tbody>
                {r.columns.map((c) => (
                  <tr key={c.column}>
                    <td>
                      <Mark status={c.explained ? 'passed' : 'failed'} /> {c.column}
                      {c.unit && c.unit !== '1' && ` [${c.unit}]`}
                    </td>
                    <td className="num">{c.rmsBefore == null ? '–' : formatNumber(c.rmsBefore, 3)}</td>
                    <td className="num">{formatNumber(c.rms, 3)}</td>
                    {c.noise != null && <td className="num">{formatNumber(c.noise, 3)}</td>}
                  </tr>
                ))}
              </tbody>
            </table>
            {r.status === 'unexplained' && (
              <p>{r.message.slice(r.message.search(/The model does not|But none/)).trim()}</p>
            )}
            {r.notes.map((n) => (
              <p key={n} className="quiet">
                {n}
              </p>
            ))}
            {r.status !== 'undetermined' && (
              <button
                className="primary"
                data-testid="fit-apply"
                disabled={changed}
                onClick={() => apply(r.set, 6)}
              >
                {Object.keys(r.set).length > 1 ? 'Use these values' : 'Use this value'}
              </button>
            )}
          </div>
        </div>
      )}
    </div>
  )
}

export function Fit() {
  const scalars = useScalars(),
    signals = useSignals(),
    doc = useStore((s) => s.doc),
    busy = useStore((s) => s.job),
    id = doc.id
  const [s, setS] = useState<Setup | null>(kept.setup?.doc === id ? kept.setup : null),
    [res, setRes] = useState(kept.setup?.doc === id ? kept.res : null)
  useEffect(() => {
    kept = { setup: s, res }
  }, [s, res])
  const key = mathKey(doc) + checkKey(doc),
    now = Object.fromEntries(scalars.map((q) => [q.name, q.value])),
    used = s ? Object.keys(s.signals) : [],
    set = (p: Partial<Setup>) => setS((q) => q && { ...q, ...p })
  const load = async (f?: File) => {
    if (!f) return
    if (f.size > 20e6)
      return useStore
        .getState()
        .toast('This file is larger than 20 MB. Use the command line for it: opendynamics fit.', 'error')
    try {
      const text = await f.text(),
        r = await engine.call<{ columns: Setup['columns']; from: number; to: number }>('recording', { text })
      setS({
        doc: id,
        name: f.name,
        text,
        ...r,
        signals: Object.fromEntries(
          r.columns.filter((c) => signals.some((q) => q.name === c.name)).map((c) => [c.name, c.name]),
        ),
        noise: {},
        free: s?.free ?? {},
        each: s?.each ?? false,
      })
      setRes(null)
    } catch (e) {
      useStore.getState().toast((e as Error).message, 'error')
    }
  }
  const noisy = used.filter((c) => s!.noise[c] > 0).length
  const go = async () => {
    const r = await useStore
      .getState()
      .work<Fitted>('Fitting', 'fit', {
        data: s!.text,
        ranges: s!.free,
        signals: s!.signals,
        noise: noisy ? Object.fromEntries(used.map((c) => [c, s!.noise[c]])) : {},
        each: s!.each,
      })
    if (r && r.status !== 'cancelled') setRes({ key, r })
  }
  return (
    <div className="explore roomy">
      <section className="explore-form">
        <label className="pick-file">
          <span className="button">{s ? 'Choose another file' : 'Choose a CSV file'}</span>
          <input
            type="file"
            data-testid="fit-file"
            accept=".csv,.txt,text/csv,text/plain"
            onChange={(ev) => {
              load(ev.target.files?.[0])
              ev.target.value = ''
            }}
          />
        </label>
        {s && (
          <>
            <p className="quiet">
              {s.name}: {formatNumber(s.from, 4)} to {formatNumber(s.to, 4)} s
            </p>
            {s.columns.map((c) => (
              <div key={c.name} className="tune-row">
                <div className="field wide">
                  <label htmlFor={`fit-${c.name}`}>
                    {c.name}
                    {c.unit && ` [${c.unit}]`}
                    <span className="quiet"> · {c.points} readings</span>
                  </label>
                  <select
                    id={`fit-${c.name}`}
                    data-testid={`fit-column-${c.name}`}
                    value={s.signals[c.name] ?? ''}
                    onChange={(ev) => {
                      const { [c.name]: _old, ...rest } = s.signals
                      set({ signals: ev.target.value ? { ...rest, [c.name]: ev.target.value } : rest })
                    }}
                  >
                    <option value="">not used</option>
                    {signals.map((q) => (
                      <option key={q.name} value={q.name}>
                        {q.label}
                      </option>
                    ))}
                  </select>
                </div>
                {s.signals[c.name] && (
                  <Field
                    label="Noise, if known"
                    unit={c.unit || signals.find((q) => q.name === s.signals[c.name])?.unit}
                    testId={`fit-noise-${c.name}`}
                    value={s.noise[c.name] ? String(s.noise[c.name]) : ''}
                    parse={((t: string) => (t.trim() ? number(0)(t) : { ok: 0 })) as never}
                    onCommit={(v) => set({ noise: { ...s.noise, [c.name]: v } })}
                  />
                )}
              </div>
            ))}
            {noisy > 0 && noisy < used.length && (
              <p className="diag">State the noise of every column that is used, or of none.</p>
            )}
            {Object.entries(s.free).map(([k, r]) => (
              <div key={k} className="tune-row">
                <div className="row">
                  <b>{k}</b>
                  <span className="spacer" />
                  <button
                    className="link"
                    onClick={() => {
                      const { [k]: _gone, ...rest } = s.free
                      set({ free: rest })
                    }}
                  >
                    Remove
                  </button>
                </div>
                <div className="pair">
                  {(
                    [
                      ['From', 0],
                      ['To', 1],
                    ] as const
                  ).map(([l, i]) => (
                    <Field
                      key={l}
                      label={l}
                      value={String(r[i])}
                      parse={number() as never}
                      onCommit={(x) =>
                        set({ free: { ...s.free, [k]: (i ? [r[0], x] : [x, r[1]]) as [number, number] } })
                      }
                    />
                  ))}
                </div>
              </div>
            ))}
            <div className="field wide">
              <label htmlFor="fit-add">May change</label>
              <select
                id="fit-add"
                data-testid="fit-add"
                value=""
                onChange={(ev) => {
                  const k = ev.target.value
                  if (k) set({ free: { ...s.free, [k]: around(now[k]) } })
                }}
              >
                <option value="">Add a value…</option>
                {scalars
                  .filter((q) => !s.free[q.name])
                  .map((q) => (
                    <option key={q.name} value={q.name}>
                      {q.name} = {formatNumber(q.value, 4)}
                    </option>
                  ))}
              </select>
            </div>
            <label className="row">
              <input
                type="checkbox"
                data-testid="fit-each"
                checked={s.each}
                onChange={(ev) => set({ each: ev.target.checked })}
              />
              Change only one at a time: which of them explains the data?
            </label>
            <button
              className="primary"
              data-testid="fit-run"
              disabled={
                !used.length ||
                !Object.keys(s.free).length ||
                !!busy ||
                (noisy > 0 && noisy < used.length) ||
                Object.values(s.free).some(([a, b]) => a >= b)
              }
              onClick={go}
            >
              Fit
            </button>
          </>
        )}
      </section>
      <section>
        {!res || !s ? (
          <div className="blank quiet">
            <p>
              Finds values with which the model reproduces a measurement, and says whether the data determine
              them.
            </p>
            <p>
              The first line of the file names the columns, the first column is the time in seconds. The model
              must be driven like the real system was.
            </p>
          </div>
        ) : (
          <Result r={res.r} changed={res.key !== key} />
        )}
      </section>
    </div>
  )
}
