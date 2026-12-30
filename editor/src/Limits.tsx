// How far can one value go before a check fails?
import { useState } from 'react'
import { useStore } from './store'
import { formatNumber, mathKey } from './doc'
import { checkKey, demand, experimentOf, type Status } from './demands'
import { Mark, useSignals } from './Checks'
import { Field, number } from './Inspector'
import { around, useScalars } from './scalars'

interface Beyond {
  value: number
  status: Status
  checks: { id: string; status: Status; message: string; scenario: string }[]
}
interface Part {
  from: number
  to: number
  below: Beyond | null
  above: Beyond | null
}
interface LimitsResult {
  status: 'found' | 'all-pass' | 'none-pass' | 'cancelled'
  parameter: string
  unit: string
  range: [number, number]
  now: number
  parts: Part[]
  message: string
  notes: string[]
  evaluations: number
  tried: { value: number; status: Status }[]
}

/** The range as a line: the permitted part as a bar with its limits, and every value that was tried. */
function RangeBar({ r }: { r: LimitsResult }) {
  const w = 560,
    h = 92,
    L = 18,
    y = 44,
    [lo, hi] = r.range,
    log = lo > 0 && hi / lo >= 20,
    f = log ? Math.log : (v: number) => v,
    X = (v: number) => L + ((f(v) - f(lo)) / (f(hi) - f(lo))) * (w - 2 * L)
  const label = (v: number, side: 'start' | 'end') => (
    <text
      key={side + v}
      x={Math.max(
        L + (side === 'end' ? 34 : 0),
        Math.min(w - L - (side === 'start' ? 34 : 0), X(v) + (side === 'end' ? -5 : 5)),
      )}
      y={y - 14}
      textAnchor={side}
      className="title"
    >
      {formatNumber(v)}
    </text>
  )
  return (
    <svg className="chart" viewBox={`0 0 ${w} ${h}`} width="100%" role="img" aria-label={r.message}>
      <line className="axis" x1={L} x2={w - L} y1={y} y2={y} />
      {r.parts.map((p) => (
        <g key={p.from} className="cell passed fixed">
          <rect x={X(p.from)} width={Math.max(3, X(p.to) - X(p.from))} y={y - 7} height="14" rx="3" />
        </g>
      ))}
      {r.tried.map((q) => (
        <g key={q.value} className={`dot fixed ${q.status}`} transform={`translate(${X(q.value)} ${y})`}>
          {q.status === 'passed' ? (
            <circle r="3.5" />
          ) : (
            <path d="M-3.500 -3.500L3.500 3.500M3.500 -3.500L-3.500 3.500" />
          )}
        </g>
      ))}
      {r.parts.flatMap((p) => [p.below && label(p.from, 'end'), p.above && label(p.to, 'start')])}
      {r.now >= lo && r.now <= hi && (
        <g>
          <line className="axis" x1={X(r.now)} x2={X(r.now)} y1={y + 10} y2={y + 22} />
          <text x={Math.max(L + 12, Math.min(w - L - 12, X(r.now)))} y={y + 34} textAnchor="middle">
            now
          </text>
        </g>
      )}
      <text x={L} y={h - 3}>
        {formatNumber(lo, 4)}
      </text>
      <text x={w - L} y={h - 3} textAnchor="end">
        {formatNumber(hi, 4)}
      </text>
      <text x={w / 2} y={h - 3} textAnchor="middle">
        {r.parameter}
        {r.unit && r.unit !== '1' ? ` [${r.unit}]` : ''}
      </text>
    </svg>
  )
}

/** At a limit the measured value equals the bound in every digit shown, so name the demand that ends there. */
function Ends({ q }: { q: Beyond }) {
  const doc = useStore((s) => s.doc),
    signals = useSignals(),
    first = q.checks[0],
    c = first && experimentOf(doc).checks.find((x) => x.id === first.id)
  if (!first) return <>nothing fails with tighter tolerances</>
  return (
    <>
      {first.status === 'invalid' || !c ? (
        first.message
      ) : (
        <>
          {first.status === 'failed' ? 'no longer holds' : 'can no longer be decided'}:{' '}
          {demand(c, signals.find((x) => x.name === c.signal)?.unit)}
        </>
      )}
      {first.scenario !== 'nominal' && <span className="quiet"> In variation {first.scenario}.</span>}
    </>
  )
}

export function Limits() {
  const scalars = useScalars(),
    doc = useStore((s) => s.doc),
    busy = useStore((s) => s.job),
    e = experimentOf(doc),
    [ax, setAx] = useState<{ name: string; lo: number; hi: number } | null>(null),
    [res, setRes] = useState<{ key: string; r: LimitsResult } | null>(null)
  const key = mathKey(doc) + checkKey(doc),
    r = res?.r,
    unit = r && r.unit !== '1' ? r.unit : ''
  const go = async () => {
    const q = await useStore
      .getState()
      .work<LimitsResult>('Searching', 'limits', { parameter: ax!.name, range: [ax!.lo, ax!.hi] })
    if (q && q.status !== 'cancelled') setRes({ key, r: q })
  }
  return (
    <div className="explore">
      <section className="explore-form">
        <div className="field wide">
          <label htmlFor="limits-of">How far can this go?</label>
          <select
            id="limits-of"
            data-testid="limits-of"
            value={ax?.name ?? ''}
            onChange={(ev) => {
              const q = scalars.find((x) => x.name === ev.target.value)
              setAx(q ? { name: q.name, lo: around(q.value)[0], hi: around(q.value)[1] } : null)
            }}
          >
            <option value="">Choose a value…</option>
            {scalars.map((q) => (
              <option key={q.name} value={q.name}>
                {q.name} = {formatNumber(q.value, 4)}
              </option>
            ))}
          </select>
        </div>
        {ax && (
          <div className="pair">
            {(['lo', 'hi'] as const).map((f) => (
              <Field
                key={f}
                wide
                label={f === 'lo' ? 'Search from' : 'To'}
                testId={`limits-${f}`}
                value={String(ax[f])}
                parse={number() as never}
                onCommit={(v) => setAx({ ...ax, [f]: v })}
              />
            ))}
          </div>
        )}
        <button
          className="primary"
          data-testid="limits-run"
          disabled={!ax || ax.lo >= ax.hi || !!busy || !e.checks.length}
          onClick={go}
        >
          Find the limits
        </button>
        {!e.checks.length && (
          <p className="quiet">Add checks first: they tell the search what is acceptable.</p>
        )}
      </section>
      <section>
        {!r ? (
          <p className="blank quiet">
            Finds the range of one value in which every check passes in every variation, and what fails beyond
            it.
          </p>
        ) : (
          <>
            {res!.key !== key && <p className="stale">The model has changed since this search.</p>}
            <p className={`verdict ${r.parts.length ? 'passed' : 'failed'}`} data-testid="limits-found">
              {r.status === 'none-pass'
                ? 'No value tried in this range passes every check'
                : r.status === 'all-pass'
                  ? 'Every check passes in the whole range'
                  : `Every check passes from ${r.parts.map((p) => `${formatNumber(p.from)} to ${formatNumber(p.to)}${unit && ` ${unit}`}`).join(', and from ')}`}
            </p>
            <RangeBar r={r} />
            {r.status === 'none-pass' ? (
              <p>{r.message}</p>
            ) : (
              <ul className="beyond">
                {r.parts.flatMap((p) =>
                  (
                    [
                      ['Below', p.from, p.below],
                      ['Above', p.to, p.above],
                    ] as const
                  ).map(
                    ([side, v, q]) =>
                      q && (
                        <li key={side + v}>
                          <Mark status={q.checks[0]?.status ?? q.status} />{' '}
                          <span>
                            <b>
                              {side} {formatNumber(v)}:
                            </b>{' '}
                            <Ends q={q} />
                          </span>
                        </li>
                      ),
                  ),
                )}
              </ul>
            )}
            {r.notes.map((n) => (
              <p key={n} className="quiet">
                {n}
              </p>
            ))}
          </>
        )}
      </section>
    </div>
  )
}
