import { useEffect, useMemo, useRef, useState } from 'react'
import { useStore } from './store'
import { engine, EngineError } from './api'
import { formatNumber, matrixText, parseMatrix } from './doc'
import { palette } from './Plot'

type C = [number, number]
interface Result {
  A: number[][]
  B: number[][]
  C: number[][]
  D: number[][]
  states: string[]
  residual: number
  warnings: string[]
  poles: C[]
  zeros: C[]
  stable: boolean
  w: number[]
  mag: number[]
  phase: number[]
  nyquist: C[]
  step: { t: number[]; y: number[] }
  margins: { gm: number | null; wgm: number | null; pm: number | null; wpm: number | null }
  rlocus: { K: number[]; roots: C[][] } | null
  uncontrollable: C[]
  unobservable: C[]
  x: number[]
  t: number
}
interface Series {
  x: number[]
  y: number[]
  color: string
  dash?: string
  width?: number
}
interface Mark {
  x: number
  y: number
  kind: 'x' | 'o' | '+'
  color: string
}

/** Small static-axis chart for frequency and complex-plane plots, with a nearest-point readout. */
export function Chart({
  title,
  xlabel,
  ylabel,
  series,
  marks = [],
  logx,
  equal,
  w,
  h,
  hline,
  readout,
}: {
  title: string
  xlabel: string
  ylabel: string
  series: Series[]
  marks?: Mark[]
  logx?: boolean
  equal?: boolean
  w: number
  h: number
  hline?: number[]
  readout?: (s: number, i: number) => string
}) {
  const [near, setNear] = useState<{ s: number; i: number } | null>(null)
  const M = { l: 54, r: 12, t: 24, b: 34 },
    pw = w - M.l - M.r,
    ph = h - M.t - M.b
  const f = (v: number) => (logx ? Math.log10(v) : v)
  const ok = (v: number) => Number.isFinite(v)
  const xs = [...series.flatMap((s) => s.x.map(f)), ...marks.map((m) => m.x)].filter(ok),
    ys = [...series.flatMap((s) => s.y), ...marks.map((m) => m.y)].filter(ok)
  if (!xs.length || pw < 20 || ph < 20) return null
  let [x0, x1, y0, y1] = [Math.min(...xs), Math.max(...xs), Math.min(...ys), Math.max(...ys)]
  const pad = (a: number, b: number, k: number) => {
    const s = b - a || Math.max(1, Math.abs(a) * 0.2)
    return [a - k * s, b + k * s]
  }
  if (!logx) [x0, x1] = pad(x0, x1, equal ? 0.12 : 0)
  ;[y0, y1] = pad(y0, y1, 0.08)
  if (equal) {
    const k = Math.max((x1 - x0) / pw, (y1 - y0) / ph),
      cx = (x0 + x1) / 2,
      cy = (y0 + y1) / 2
    ;[x0, x1, y0, y1] = [cx - (k * pw) / 2, cx + (k * pw) / 2, cy - (k * ph) / 2, cy + (k * ph) / 2]
  }
  const X = (v: number) => M.l + ((v - x0) / (x1 - x0)) * pw,
    Y = (v: number) => M.t + (1 - (v - y0) / (y1 - y0)) * ph
  const ticks = (a: number, b: number, n: number) => {
    const raw = (b - a) / n,
      p = 10 ** Math.floor(Math.log10(raw)),
      s = [1, 2, 5, 10].map((q) => q * p).find((q) => q >= raw)!
    const r = []
    for (let v = Math.ceil(a / s) * s; v <= b + 1e-9 * s; v += s) r.push(Math.abs(v) < 1e-9 * s ? 0 : v)
    return r
  }
  const xt = logx
      ? Array.from({ length: Math.floor(x1) - Math.ceil(x0) + 1 }, (_, i) => Math.ceil(x0) + i)
      : ticks(x0, x1, Math.max(2, pw / 70)),
    yt = ticks(y0, y1, Math.max(2, ph / 40))
  const path = (s: Series) => {
    let d = '',
      pen = false
    s.x.forEach((v, i) => {
      const a = X(f(v)),
        b = Y(s.y[i])
      if (!ok(a) || !ok(b)) {
        pen = false
        return
      }
      d += `${pen ? 'L' : 'M'}${a.toFixed(1)},${b.toFixed(1)}`
      pen = true
    })
    return d
  }
  const move = (e: React.PointerEvent<SVGSVGElement>) => {
    const r = e.currentTarget.getBoundingClientRect(),
      px = e.clientX - r.left,
      py = e.clientY - r.top
    let best = { s: 0, i: 0 },
      d = Infinity
    series.forEach((s, si) =>
      s.x.forEach((v, i) => {
        const q = equal ? Math.hypot(X(f(v)) - px, Y(s.y[i]) - py) : Math.abs(X(f(v)) - px)
        if (q < d) {
          d = q
          best = { s: si, i }
        }
      }),
    )
    setNear(d < 60 ? best : null)
  }
  const n =
    near && series[near.s]?.x[near.i] != null
      ? { x: X(f(series[near.s].x[near.i])), y: Y(series[near.s].y[near.i]) }
      : null
  const id = title.replace(/\W/g, '')
  return (
    <svg
      className="chart"
      width={w}
      height={h}
      role="img"
      aria-label={title}
      onPointerMove={move}
      onPointerLeave={() => setNear(null)}
    >
      <clipPath id={id}>
        <rect x={M.l} y={M.t} width={pw} height={ph} />
      </clipPath>
      <text x={M.l} y={15} className="title">
        {title}
      </text>
      {xt.map((v) => (
        <g key={v}>
          <line x1={X(v)} x2={X(v)} y1={M.t} y2={M.t + ph} className="grid" />
          <text x={X(v)} y={M.t + ph + 14} textAnchor="middle">
            {logx ? (
              <>
                10
                <tspan dy="-4" fontSize="8">
                  {v}
                </tspan>
              </>
            ) : (
              formatNumber(v, 3)
            )}
          </text>
        </g>
      ))}
      {yt.map((v) => (
        <g key={v}>
          <line x1={M.l} x2={M.l + pw} y1={Y(v)} y2={Y(v)} className="grid" />
          <text x={M.l - 6} y={Y(v) + 4} textAnchor="end">
            {formatNumber(v, 3)}
          </text>
        </g>
      ))}
      <text x={M.l + pw / 2} y={h - 4} textAnchor="middle">
        {xlabel}
      </text>
      <text transform={`translate(11 ${M.t + ph / 2}) rotate(-90)`} textAnchor="middle">
        {ylabel}
      </text>
      <g clipPath={`url(#${id})`}>
        {equal && (
          <>
            <line x1={X(0)} x2={X(0)} y1={M.t} y2={M.t + ph} className="axis" />
            <line x1={M.l} x2={M.l + pw} y1={Y(0)} y2={Y(0)} className="axis" />
          </>
        )}
        {hline?.map((v) => (
          <line key={v} x1={M.l} x2={M.l + pw} y1={Y(v)} y2={Y(v)} className="axis" />
        ))}
        {series.map((s, i) => (
          <path
            key={i}
            d={path(s)}
            fill="none"
            stroke={s.color}
            strokeWidth={s.width ?? 2}
            strokeDasharray={s.dash}
          />
        ))}
        {marks.map((m, i) => {
          const a = X(m.x),
            b = Y(m.y)
          return m.kind === 'o' ? (
            <circle key={i} cx={a} cy={b} r={5} fill="none" stroke={m.color} strokeWidth={2} />
          ) : (
            <path
              key={i}
              d={
                m.kind === 'x'
                  ? `M${a - 5},${b - 5}l10,10M${a - 5},${b + 5}l10,-10`
                  : `M${a - 6},${b}h12M${a},${b - 6}v12`
              }
              stroke={m.color}
              strokeWidth={2}
            />
          )
        })}
        {n && <circle cx={n.x} cy={n.y} r={4} fill={series[near!.s].color} className="ring" />}
      </g>
      {n && (
        <text x={M.l + pw} y={15} textAnchor="end" className="read">
          {readout
            ? readout(near!.s, near!.i)
            : `${formatNumber(series[near!.s].x[near!.i], 4)}, ${formatNumber(series[near!.s].y[near!.i], 4)}`}
        </text>
      )}
    </svg>
  )
}
const cx = (c: C) =>
  Math.abs(c[1]) < 1e-9 * Math.max(1, Math.abs(c[0]))
    ? formatNumber(c[0], 4)
    : `${formatNumber(c[0], 4)} ${c[1] < 0 ? '−' : '+'} ${formatNumber(Math.abs(c[1]), 4)}i`

export function AnalysisPanel({ height }: { height: number }) {
  const doc = useStore((s) => s.doc),
    theme = useStore((s) => s.theme),
    terminals = useStore((s) => s.terminals),
    types = useStore((s) => s.types),
    rev = useStore((s) => s.revision)
  const options = useMemo(
    () =>
      Object.entries(doc.blocks).flatMap(([id, b]) =>
        (terminals[id]?.outputs ?? types[b.type]?.outputs ?? [])
          .filter((p) => p.kind === 'signal' && !p.probe && b.type !== 'core.subsystem')
          .map((p) => ({
            v: `${id}.${p.name}`,
            l: `${b.name}${(terminals[id]?.outputs.filter((q) => !q.probe).length ?? 1) > 1 ? ` · ${p.label}` : ''}`,
            src: !terminals[id]?.inputs.length,
          })),
      ),
    [doc, terminals, types],
  )
  const [input, setInput] = useState(''),
    [output, setOutput] = useState(''),
    [open, setOpen] = useState(false),
    [at, setAt] = useState('steady'),
    [time, setTime] = useState('0')
  const [res, setRes] = useState<Result | null>(null),
    [err, setErr] = useState<{ m: string; h?: string } | null>(null),
    [busy, setBusy] = useState(false),
    [forRev, setForRev] = useState(0),
    [view, setView] = useState<'bode' | 'nyquist' | 'rlocus' | 'step' | 'matrices' | 'lqr'>('bode')
  const box = useRef<HTMLDivElement>(null),
    [w, setW] = useState(800)
  useEffect(() => {
    const ro = new ResizeObserver((e) => setW(e[0].contentRect.width))
    ro.observe(box.current!)
    return () => ro.disconnect()
  }, [])
  const i = options.some((o) => o.v === input)
      ? input
      : (options.find((o) => o.src)?.v ?? options[0]?.v ?? ''),
    o = options.some((q) => q.v === output)
      ? output
      : (options.filter((q) => !q.src).at(-1)?.v ?? options.at(-1)?.v ?? '')
  const go = async () => {
    setBusy(true)
    setErr(null)
    const s = useStore.getState()
    try {
      setRes(
        await engine.call('analyse', {
          model: s.doc,
          file: s.file,
          input: i,
          output: o,
          openloop: open,
          at: at === 'time' ? Number(time) : at,
        }),
      )
      setForRev(s.revision)
    } catch (e) {
      setRes(null)
      setErr({ m: (e as Error).message, h: e instanceof EngineError ? e.diagnostics[0]?.hint : '' })
    }
    setBusy(false)
  }
  const c = palette[theme],
    H = Math.max(170, height - 60),
    W = Math.max(240, w - 270)
  return (
    <div className="analysis" ref={box}>
      <div className="analysis-form">
        <div className="field">
          <label htmlFor="lin-in">Input added at</label>
          <select id="lin-in" value={i} onChange={(e) => setInput(e.target.value)}>
            {options.map((q) => (
              <option key={q.v} value={q.v}>
                {q.l}
              </option>
            ))}
          </select>
        </div>
        <div className="field">
          <label htmlFor="lin-out">Output</label>
          <select id="lin-out" value={o} onChange={(e) => setOutput(e.target.value)}>
            {options.map((q) => (
              <option key={q.v} value={q.v}>
                {q.l}
              </option>
            ))}
          </select>
        </div>
        <div className="field check">
          <label title="Cut the wire at the input, so that the result is the loop transfer function used for margins">
            <input type="checkbox" checked={open} onChange={(e) => setOpen(e.target.checked)} />
            Open the loop at the input
          </label>
        </div>
        <div className="field">
          <label htmlFor="lin-at">Operating point</label>
          <select id="lin-at" value={at} onChange={(e) => setAt(e.target.value)}>
            <option value="steady">steady state</option>
            <option value="initial">initial state</option>
            <option value="time">at a time</option>
          </select>
        </div>
        {at === 'time' && (
          <div className="field">
            <label htmlFor="lin-t">Time</label>
            <span className="input">
              <input id="lin-t" value={time} onChange={(e) => setTime(e.target.value)} />
              <span className="unit">s</span>
            </span>
          </div>
        )}
        <button className="primary" disabled={busy || !options.length} onClick={go} data-testid="analyse">
          {busy ? 'Working…' : 'Linearise'}
        </button>
        {res && forRev !== rev && <p className="stale">The model changed since this analysis.</p>}
        {res && (
          <div className="facts">
            <p>
              <strong>{res.stable ? 'Stable' : 'Unstable'}</strong>
            </p>
            <p>Poles: {res.poles.map(cx).join(', ') || 'none'}</p>
            <p>Zeros: {res.zeros.map(cx).join(', ') || 'none'}</p>
            {open && (
              <p>
                Gain margin{' '}
                {res.margins.gm != null
                  ? `${formatNumber(20 * Math.log10(res.margins.gm), 4)} dB at ${formatNumber(res.margins.wgm!, 4)} rad/s`
                  : 'unlimited'}
                . Phase margin{' '}
                {res.margins.pm != null
                  ? `${formatNumber(res.margins.pm, 4)}° at ${formatNumber(res.margins.wpm!, 4)} rad/s`
                  : 'unlimited'}
                .{' '}
                {res.margins.gm != null || res.margins.pm != null
                  ? 'Assumes negative feedback closes the loop.'
                  : ''}
              </p>
            )}
            {res.uncontrollable.length > 0 && (
              <p>Not controllable from this input: {res.uncontrollable.map(cx).join(', ')}</p>
            )}
            {res.unobservable.length > 0 && (
              <p>Not observable from this output: {res.unobservable.map(cx).join(', ')}</p>
            )}
            <p className="quiet">Operating-point residual {formatNumber(res.residual, 2)}</p>
          </div>
        )}
        {res?.warnings.map((q, k) => (
          <p key={k} className="diag warning">
            {q}
          </p>
        ))}
        {err && (
          <div className="diag error">
            <strong>{err.m}</strong>
            {err.h && <p>{err.h}</p>}
          </div>
        )}
      </div>
      <div className="analysis-view">
        <div className="subtabs" role="tablist">
          {(
            [
              ['bode', 'Bode'],
              ['nyquist', 'Nyquist'],
              ['rlocus', 'Root locus'],
              ['step', 'Step'],
              ['matrices', 'Matrices'],
              ['lqr', 'LQR design'],
            ] as const
          ).map(([k, l]) => (
            <button key={k} role="tab" aria-selected={view === k} onClick={() => setView(k)}>
              {l}
            </button>
          ))}
        </div>
        {view === 'lqr' ? (
          <Lqr res={res} />
        ) : !res ? (
          <p className="blank quiet">Choose where the input enters and what to observe, then linearise.</p>
        ) : view === 'bode' ? (
          <div className="pair">
            <Chart
              title="Magnitude"
              xlabel="ω [rad/s]"
              ylabel="dB"
              logx
              w={W / 2 - 6}
              h={H}
              hline={[0]}
              series={[{ x: res.w, y: res.mag, color: c[0] }]}
              readout={(_s, k) => `${formatNumber(res.w[k], 3)} rad/s  ${formatNumber(res.mag[k], 4)} dB`}
            />
            <Chart
              title="Phase"
              xlabel="ω [rad/s]"
              ylabel="degrees"
              logx
              w={W / 2 - 6}
              h={H}
              series={[{ x: res.w, y: res.phase, color: c[0] }]}
              readout={(_s, k) => `${formatNumber(res.w[k], 3)} rad/s  ${formatNumber(res.phase[k], 4)}°`}
            />
          </div>
        ) : view === 'nyquist' ? (
          <Chart
            title="Nyquist, dashed for negative frequencies"
            xlabel="Real"
            ylabel="Imaginary"
            equal
            w={W}
            h={H}
            marks={[{ x: -1, y: 0, kind: '+', color: c[7] }]}
            series={[
              { x: res.nyquist.map((p) => p[0]), y: res.nyquist.map((p) => p[1]), color: c[0] },
              { x: res.nyquist.map((p) => p[0]), y: res.nyquist.map((p) => -p[1]), color: c[0], dash: '5 4' },
            ]}
            readout={(s, k) => `ω = ${s ? '−' : ''}${formatNumber(res.w[k], 3)}`}
          />
        ) : view === 'rlocus' ? (
          res.rlocus ? (
            <Chart
              title="Root locus for negative feedback with gain K"
              xlabel="Real"
              ylabel="Imaginary"
              equal
              w={W}
              h={H}
              series={res.poles.map((_, j) => ({
                x: res.rlocus!.roots.map((r) => r[j]?.[0]),
                y: res.rlocus!.roots.map((r) => r[j]?.[1]),
                color: c[j % 8],
              }))}
              marks={[
                ...res.poles.map((p) => ({ x: p[0], y: p[1], kind: 'x' as const, color: 'var(--ink)' })),
                ...res.zeros.map((p) => ({ x: p[0], y: p[1], kind: 'o' as const, color: 'var(--ink)' })),
              ]}
              readout={(_s, k) => `K = ${formatNumber(res.rlocus!.K[k], 3)}`}
            />
          ) : (
            <p className="blank quiet">No locus: this path has no poles.</p>
          )
        ) : view === 'step' ? (
          <Chart
            title="Step response of the linear model"
            xlabel="t [s]"
            ylabel="Output change"
            w={W}
            h={H}
            series={[{ x: res.step.t, y: res.step.y, color: c[0] }]}
          />
        ) : (
          <div className="matrices">
            <p>States: {res.states.join(', ') || 'none'}</p>
            {(['A', 'B', 'C', 'D'] as const).map((k) => (
              <p key={k}>
                <strong>{k}</strong> ={' '}
                <code>{matrixText(res[k].map((r) => r.map((v) => +v.toPrecision(8))))}</code>
              </p>
            ))}
          </div>
        )}
      </div>
    </div>
  )
}

function Lqr({ res }: { res: Result | null }) {
  const [A, setA] = useState('[0 1; 0 0]'),
    [B, setB] = useState('[0; 1]'),
    [Q, setQ] = useState('[1 0; 0 1]'),
    [R, setR] = useState('[1]')
  const [out, setOut] = useState<any>(null),
    [err, setErr] = useState<string | null>(null)
  const go = async () => {
    const m = [A, B, Q, R].map(parseMatrix)
    if (m.some((q) => !q)) return setErr('Write each matrix with rows separated by semicolons.')
    try {
      setErr(null)
      setOut(await engine.call('design', { kind: 'lqr', A: m[0], B: m[1], Q: m[2], R: m[3] }))
    } catch (e) {
      setOut(null)
      setErr((e as Error).message)
    }
  }
  return (
    <div className="lqr">
      <p className="quiet">
        Finds K for u = −K x that minimises ∫ (xᵀQx + uᵀRu) dt. The order of K follows the order of the
        states.
      </p>
      {(
        [
          ['A', A, setA],
          ['B', B, setB],
          ['Q', Q, setQ],
          ['R', R, setR],
        ] as const
      ).map(([k, v, f]) => (
        <div className="field" key={k}>
          <label htmlFor={`lqr-${k}`}>{k}</label>
          <input id={`lqr-${k}`} value={v} onChange={(e) => f(e.target.value)} />
        </div>
      ))}
      <div className="row">
        {res && (
          <button
            onClick={() => {
              setA(matrixText(res.A))
              setB(matrixText(res.B))
              const n = res.A.length
              setQ(
                matrixText(
                  Array.from({ length: n }, (_, i) => Array.from({ length: n }, (_, j) => +(i === j))),
                ),
              )
            }}
          >
            Use the linearised plant
          </button>
        )}
        <button className="primary" onClick={go}>
          Compute gain
        </button>
      </div>
      {err && <p className="diag error">{err}</p>}
      {out && (
        <div>
          <p>
            <strong>K</strong> ={' '}
            <code>{matrixText(out.K.map((r: number[]) => r.map((v) => +v.toPrecision(8))))}</code>
          </p>
          <p>Closed-loop poles: {out.poles.map(cx).join(', ')}</p>
          <p className="quiet">Riccati residual {formatNumber(out.residual, 2)}</p>
        </div>
      )}
    </div>
  )
}
