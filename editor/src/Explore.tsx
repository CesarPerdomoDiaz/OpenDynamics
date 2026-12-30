import { useState, type CSSProperties } from 'react'
import { useStore } from './store'
import { formatNumber, mathKey } from './doc'
import { checkKey, demand, experimentOf, type Status, type Verdict } from './demands'
import { Mark, put } from './Checks'
import { Field, number } from './Inspector'
import { apply, ticks, useScalars } from './scalars'
import { Limits } from './Limits'
import { Fit } from './Fit'

interface Row {
  set: Record<string, number>
  status: Status
  measured: (number | null)[]
  statuses: Status[]
  relativeMargin: (number | null)[]
}
interface SweepResult {
  parameters: string[]
  values: number[][]
  checks: { id: string }[]
  rows: Row[]
  count: number
  passing: number
}
interface Tuned {
  status: string
  set: Record<string, number>
  start: Record<string, number>
  valueBefore: number | null
  valueAfter: number | null
  objective: string
  evaluations: number
  notes: string[]
  before: { checks: Verdict[] }
  after: { checks: Verdict[] }
  holdout: { summary: string; status: string } | null
}

/** One value against one parameter, with the present value of the diagram marked. */
function Curve({ r, k, now }: { r: SweepResult; k: number; now?: number }) {
  const [hover, setHover] = useState<number | null>(null),
    w = 560,
    h = 210,
    L = 64,
    B = 34,
    x = r.values[0],
    y = r.rows.map((q) => q.measured[k])
  const ys = y.filter((v): v is number => v != null && Number.isFinite(v)),
    log = x[0] > 0 && x[x.length - 1] / x[0] >= 20
  if (!ys.length) return <p className="quiet">This check has no number to plot here.</p>
  const lo = Math.min(...ys),
    hi = Math.max(...ys),
    pad = (hi - lo || Math.abs(hi) || 1) * 0.08,
    f = log ? Math.log : (v: number) => v
  const X = (v: number) => L + ((f(v) - f(x[0])) / (f(x[x.length - 1]) - f(x[0]) || 1)) * (w - L - 16),
    Y = (v: number) => 12 + (1 - (v - lo + pad) / (hi - lo + 2 * pad)) * (h - 12 - B)
  const at = hover ?? null
  return (
    <svg
      className="chart"
      viewBox={`0 0 ${w} ${h}`}
      width="100%"
      role="img"
      aria-label={`${r.checks[k].id} against ${r.parameters[0]}`}
      onMouseLeave={() => setHover(null)}
      onMouseMove={(e) => {
        const b = e.currentTarget.getBoundingClientRect(),
          p = ((e.clientX - b.left) / b.width) * w
        setHover(x.reduce((m, v, i) => (Math.abs(X(v) - p) < Math.abs(X(x[m]) - p) ? i : m), 0))
      }}
      onClick={() => at != null && apply(r.rows[at].set)}
    >
      {ticks(lo - pad, hi + pad).map((t) => (
        <g key={t}>
          <line className="grid" x1={L} x2={w - 16} y1={Y(t)} y2={Y(t)} />
          <text x={L - 7} y={Y(t) + 4} textAnchor="end">
            {formatNumber(t, 4)}
          </text>
        </g>
      ))}
      {(log ? x.filter((_, i) => i % Math.ceil(x.length / 6) === 0) : ticks(x[0], x[x.length - 1])).map(
        (t) => (
          <text key={t} x={X(t)} y={h - 16} textAnchor="middle">
            {formatNumber(t, 3)}
          </text>
        ),
      )}
      <text x={(L + w) / 2} y={h - 2} textAnchor="middle">
        {r.parameters[0]}
      </text>
      {now != null && now >= x[0] && now <= x[x.length - 1] && (
        <g>
          <line className="axis" x1={X(now)} x2={X(now)} y1={12} y2={h - B} strokeDasharray="4 3" />
          <text x={X(now) + 4} y={21}>
            now
          </text>
        </g>
      )}
      <polyline
        fill="none"
        stroke="var(--accent)"
        strokeWidth="2"
        points={x.map((v, i) => (y[i] == null ? '' : `${X(v)},${Y(y[i]!)}`)).join(' ')}
      />
      {x.map(
        (v, i) =>
          y[i] != null && (
            <g
              key={v}
              className={`dot ${r.rows[i].statuses[k]}`}
              transform={`translate(${X(v)} ${Y(y[i]!)})`}
            >
              {r.rows[i].statuses[k] === 'passed' ? (
                <circle r={i === at ? 6 : 4.5} />
              ) : (
                <path d="M-4 -4L4 4M4 -4L-4 4" />
              )}
            </g>
          ),
      )}
      {at != null && y[at] != null && (
        <text className="read" x={w - 18} y={12} textAnchor="end">
          {r.parameters[0]} = {formatNumber(x[at], 4)}: {formatNumber(y[at]!, 4)}, {r.rows[at].statuses[k]}
        </text>
      )}
    </svg>
  )
}
/** Two parameters: where every check passes. */
function PassMap({ r, now }: { r: SweepResult; now: Record<string, number> }) {
  const [a, b] = r.values,
    w = 560,
    h = 260,
    L = 64,
    B = 34,
    cw = (w - L - 10) / a.length,
    ch = (h - B - 8) / b.length,
    [hover, setHover] = useState<number | null>(null)
  const near = (v: number, l: number[]) =>
    l.reduce((m, q, i) => (Math.abs(q - v) < Math.abs(l[m] - v) ? i : m), 0)
  const worst = (q: Row) => Math.min(...q.relativeMargin.map((v) => v ?? -1)),
    q = hover == null ? null : r.rows[hover]
  return (
    <figure className="plot">
      <svg
        className="chart"
        viewBox={`0 0 ${w} ${h}`}
        width="100%"
        role="img"
        aria-label={`Where all checks pass, over ${r.parameters.join(' and ')}`}
      >
        {r.rows.map((row, n) => {
          const i = n % a.length,
            j = Math.floor(n / a.length),
            ok = row.status === 'passed'
          return (
            <g
              key={n}
              transform={`translate(${L + i * cw} ${8 + (b.length - 1 - j) * ch})`}
              className={`cell ${row.status}`}
              onMouseEnter={() => setHover(n)}
              onClick={() => apply(row.set)}
            >
              <rect
                width={cw - 2}
                height={ch - 2}
                rx="2"
                fillOpacity={ok ? 0.35 + 0.6 * Math.min(1, Math.max(0, worst(row)) / 0.5) : 0.25}
              />
              {cw > 18 && ch > 14 && !ok && <path d={`M${cw / 2 - 5} ${ch / 2 - 5}l8 8m0 -8l-8 8`} />}
            </g>
          )
        })}
        {now[r.parameters[0]] != null && now[r.parameters[1]] != null && (
          <rect
            className="here"
            x={L + near(now[r.parameters[0]], a) * cw - 1}
            y={8 + (b.length - 1 - near(now[r.parameters[1]], b)) * ch - 1}
            width={cw}
            height={ch}
            rx="3"
          />
        )}
        {a.map(
          (v, i) =>
            i % Math.ceil(a.length / 8) === 0 && (
              <text key={v} x={L + (i + 0.5) * cw} y={h - 18} textAnchor="middle">
                {formatNumber(v, 3)}
              </text>
            ),
        )}
        {b.map(
          (v, j) =>
            j % Math.ceil(b.length / 8) === 0 && (
              <text key={v} x={L - 6} y={8 + (b.length - 0.5 - j) * ch + 4} textAnchor="end">
                {formatNumber(v, 3)}
              </text>
            ),
        )}
        <text x={(L + w) / 2} y={h - 3} textAnchor="middle">
          {r.parameters[0]}
        </text>
        <text transform={`translate(11 ${(h - B) / 2}) rotate(-90)`} textAnchor="middle">
          {r.parameters[1]}
        </text>
      </svg>
      <figcaption className="quiet">
        {q
          ? `${Object.entries(q.set)
              .map(([k, v]) => `${k} = ${formatNumber(v, 4)}`)
              .join(', ')}: ${
              q.status === 'passed'
                ? `passes, smallest margin ${formatNumber(100 * worst(q), 3)} %`
                : `fails ${r.checks
                    .filter((_, i) => q.statuses[i] !== 'passed')
                    .map((c) => c.id)
                    .join(', ')}`
            }`
          : 'Filled: every check passes, darker with more margin. Cross: a check fails. The outline is the diagram as it is. Click a cell to use its values.'}
      </figcaption>
    </figure>
  )
}

function Sweep() {
  const scalars = useScalars(),
    doc = useStore((s) => s.doc),
    busy = useStore((s) => s.job),
    e = experimentOf(doc)
  const [ax, setAx] = useState<{ name: string; lo: number; hi: number; n: number }[]>([]),
    [res, setRes] = useState<{ key: string; r: SweepResult } | null>(null),
    [k, setK] = useState(0)
  const key = mathKey(doc) + checkKey(doc),
    now = Object.fromEntries(scalars.map((q) => [q.name, q.value]))
  const choose = (i: number, name: string) => {
    const v = now[name]
    setAx((a) => {
      const b = [...a]
      if (!name) b.splice(i, 1)
      else
        b[i] = {
          name,
          lo: +(v > 0 ? v / 4 : v < 0 ? v * 2 : 0).toPrecision(3),
          hi: +(v > 0 ? v * 4 : v < 0 ? v / 2 : 1).toPrecision(3),
          n: 13,
        }
      return b
    })
  }
  const grid = (q: { lo: number; hi: number; n: number }) =>
    Array.from(
      { length: q.n },
      (_, i) =>
        +(
          q.lo > 0 && q.hi / q.lo >= 20
            ? q.lo * (q.hi / q.lo) ** (i / (q.n - 1))
            : q.lo + ((q.hi - q.lo) * i) / (q.n - 1)
        ).toPrecision(5),
    )
  const go = async () => {
    const r = await useStore
      .getState()
      .work<SweepResult>('Sweeping', 'sweep', { over: Object.fromEntries(ax.map((q) => [q.name, grid(q)])) })
    if (r) {
      setRes({ key, r })
      setK(0)
    }
  }
  return (
    <div className="explore">
      <section className="explore-form">
        {[0, 1].map(
          (i) =>
            (i === 0 || ax[0]) && (
              <div key={i}>
                <div className="field wide">
                  <label htmlFor={`sweep-${i}`}>{i ? 'And' : 'Vary'}</label>
                  <select
                    id={`sweep-${i}`}
                    data-testid={`sweep-${i}`}
                    value={ax[i]?.name ?? ''}
                    onChange={(ev) => choose(i, ev.target.value)}
                  >
                    <option value="">{i ? 'nothing else' : 'Choose a value…'}</option>
                    {scalars
                      .filter((q) => ax[1 - i]?.name !== q.name)
                      .map((q) => (
                        <option key={q.name} value={q.name}>
                          {q.name} = {formatNumber(q.value, 4)}
                        </option>
                      ))}
                  </select>
                </div>
                {ax[i] && (
                  <div className="triple">
                    {(['lo', 'hi', 'n'] as const).map((f) => (
                      <Field
                        key={f}
                        wide
                        label={{ lo: 'From', hi: 'To', n: 'Steps' }[f]}
                        value={String(ax[i][f])}
                        parse={(f === 'n' ? number(2, 200, true) : number()) as never}
                        onCommit={(v) => setAx((a) => a.map((q, j) => (j === i ? { ...q, [f]: v } : q)))}
                      />
                    ))}
                  </div>
                )}
              </div>
            ),
        )}
        <button
          className="primary"
          data-testid="sweep-run"
          disabled={!ax[0] || !!busy || !e.checks.length || ax.some((q) => q.lo >= q.hi)}
          onClick={go}
        >
          Sweep
        </button>
        {!e.checks.length && (
          <p className="quiet">Add a check first: the sweep shows its value over the range.</p>
        )}
      </section>
      <section>
        {!res ? (
          <p className="blank quiet">
            Shows how each check depends on one value, or where all of them pass over two.
          </p>
        ) : (
          <>
            {res.key !== key && <p className="stale">The model has changed since this sweep.</p>}
            {res.r.parameters.length === 1 ? (
              <>
                <div className="subtabs" role="tablist">
                  {res.r.checks.map((c, i) => (
                    <button key={c.id} role="tab" aria-selected={i === k} onClick={() => setK(i)}>
                      {demand(e.checks.find((q) => q.id === c.id) ?? { id: c.id, kind: '', title: c.id })}
                    </button>
                  ))}
                </div>
                <Curve r={res.r} k={Math.min(k, res.r.checks.length - 1)} now={now[res.r.parameters[0]]} />
              </>
            ) : (
              <PassMap r={res.r} now={now} />
            )}
            <p className="quiet" data-testid="sweep-summary">
              All checks pass in {res.r.passing} of {res.r.count} combinations.
              {res.r.parameters.length === 1 && ' Click a point to use its value.'}
            </p>
          </>
        )}
      </section>
    </div>
  )
}

function Tune() {
  const scalars = useScalars(),
    doc = useStore((s) => s.doc),
    busy = useStore((s) => s.job),
    e = experimentOf(doc),
    tun = e.tunable ?? {},
    [res, setRes] = useState<{ key: string; r: Tuned } | null>(null)
  const key = mathKey(doc) + checkKey(doc),
    goal = e.objective?.minimize ?? '',
    now = Object.fromEntries(scalars.map((q) => [q.name, q.value]))
  const go = async () => {
    const r = await useStore.getState().work<Tuned>('Searching', 'tune', { evaluations: 400 })
    if (r) setRes({ key, r })
  }
  const r = res?.r
  return (
    <div className="explore">
      <section className="explore-form">
        {Object.entries(tun).map(([k, [lo, hi]]) => (
          <div key={k} className="tune-row">
            <div className="row">
              <b>{k}</b>
              <span className="spacer" />
              <button
                className="link"
                onClick={() =>
                  put((q) => {
                    const { [k]: _gone, ...rest } = q.tunable ?? {}
                    return { ...q, tunable: rest }
                  })
                }
              >
                Remove
              </button>
            </div>
            <div className="pair">
              {(
                [
                  ['From', lo, 0],
                  ['To', hi, 1],
                ] as const
              ).map(([l, v, i]) => (
                <Field
                  key={l}
                  label={l}
                  value={String(v)}
                  parse={number() as never}
                  onCommit={(x) =>
                    put((q) => ({
                      ...q,
                      tunable: { ...q.tunable, [k]: (i ? [lo, x] : [x, hi]) as [number, number] },
                    }))
                  }
                />
              ))}
            </div>
          </div>
        ))}
        <div className="field wide">
          <label htmlFor="tune-add">May change</label>
          <select
            id="tune-add"
            data-testid="tune-add"
            value=""
            onChange={(ev) => {
              const k = ev.target.value,
                v = now[k]
              if (k)
                put((q) => ({
                  ...q,
                  tunable: {
                    ...q.tunable,
                    [k]: (v > 0
                      ? [+(v / 20).toPrecision(2), +(v * 20).toPrecision(2)]
                      : v < 0
                        ? [+(v * 20).toPrecision(2), +(v / 20).toPrecision(2)]
                        : [0, 1]) as [number, number],
                  },
                }))
            }}
          >
            <option value="">Add a value…</option>
            {scalars
              .filter((q) => !tun[q.name])
              .map((q) => (
                <option key={q.name} value={q.name}>
                  {q.name} = {formatNumber(q.value, 4)}
                </option>
              ))}
          </select>
        </div>
        <div className="field wide">
          <label htmlFor="tune-goal">Then make smallest</label>
          <select
            id="tune-goal"
            data-testid="tune-goal"
            value={goal}
            onChange={(ev) =>
              put((q) => {
                const { objective: _old, ...rest } = q
                return ev.target.value
                  ? { ...rest, objective: { minimize: ev.target.value } }
                  : (rest as typeof q)
              })
            }
          >
            <option value="">nothing: widest margins</option>
            {e.checks
              .filter((c) => !['stable', 'phase_margin', 'gain_margin', 'final', 'between'].includes(c.kind))
              .map((c) => (
                <option key={c.id} value={c.id}>
                  {demand(c)}
                </option>
              ))}
          </select>
        </div>
        <button
          className="primary"
          data-testid="tune-run"
          disabled={!Object.keys(tun).length || !!busy || !e.checks.length}
          onClick={go}
        >
          Search
        </button>
        {!e.checks.length && (
          <p className="quiet">Add checks first: they tell the search what is acceptable.</p>
        )}
      </section>
      <section>
        {!r ? (
          <p className="blank quiet">
            Finds values that pass every check in every variation. The diagram changes only if you apply them.
          </p>
        ) : (
          <div className="tuned">
            <p className={`verdict ${r.status === 'passed' ? 'passed' : 'failed'}`} data-testid="tuned">
              {r.status === 'passed'
                ? 'Found values that pass every check'
                : r.status === 'not-robust'
                  ? 'Passes here, but not in every new variation'
                  : 'No values in these ranges pass every check'}
            </p>
            <table className="mini-table compare">
              <thead>
                <tr>
                  <th />
                  <th>Now</th>
                  <th>Proposed</th>
                </tr>
              </thead>
              <tbody>
                {Object.entries(r.set).map(([k, v]) => (
                  <tr key={k}>
                    <td>{k}</td>
                    <td className="num">{formatNumber(r.start[k], 4)}</td>
                    <td className="num">{formatNumber(v, 4)}</td>
                  </tr>
                ))}
                {r.after.checks.map((c, i) => (
                  <tr key={c.id}>
                    <td>
                      <Mark status={c.status} />{' '}
                      {demand(e.checks.find((q) => q.id === c.id) ?? { id: c.id, kind: '', title: c.id })}
                    </td>
                    <td className="num">
                      {r.before.checks[i]?.measured != null
                        ? formatNumber(r.before.checks[i].measured!, 4)
                        : '–'}
                    </td>
                    <td className="num">{c.measured != null ? formatNumber(c.measured, 4) : '–'}</td>
                  </tr>
                ))}
              </tbody>
            </table>
            {r.holdout && <p className="quiet">On variations the search never saw: {r.holdout.summary}</p>}
            {r.notes.map((n) => (
              <p key={n} className="quiet">
                {n}
              </p>
            ))}
            <button
              className="primary"
              data-testid="tune-apply"
              disabled={res!.key !== key}
              onClick={() => apply(r.set)}
            >
              Use these values
            </button>
          </div>
        )}
      </section>
    </div>
  )
}

export function ExplorePanel({ height }: { height: number }) {
  const [mode, setMode] = useState<'sweep' | 'limits' | 'tune' | 'fit'>('sweep')
  return (
    <div className="explore-wrap" style={{ '--room': `${Math.max(170, height - 96)}px` } as CSSProperties}>
      <div className="subtabs" role="tablist" aria-label="Explore">
        {(
          [
            ['sweep', 'Sweep a range'],
            ['limits', 'Find the limits'],
            ['tune', 'Search for values'],
            ['fit', 'Fit to a measurement'],
          ] as const
        ).map(([m, l]) => (
          <button
            key={m}
            role="tab"
            aria-selected={m === mode}
            data-testid={`explore-${m}`}
            onClick={() => setMode(m)}
          >
            {l}
          </button>
        ))}
      </div>
      {mode === 'sweep' ? <Sweep /> : mode === 'limits' ? <Limits /> : mode === 'tune' ? <Tune /> : <Fit />}
    </div>
  )
}
