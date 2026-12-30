import { useMemo, useState } from 'react'
import { allTerminals, useStore } from './store'
import { blockAt, formatNumber, mathKey } from './doc'
import {
  checkKey,
  complete,
  demand,
  experimentOf,
  freshCheckId,
  KINDS,
  kindOf,
  withExperiment,
  type Check,
  type Experiment,
  type Status,
  type Verdict,
} from './demands'
import { Field, number } from './Inspector'
import { engine } from './api'

const names: Record<Status | 'open', string> = {
  passed: 'passed',
  failed: 'failed',
  inconclusive: 'cannot be decided',
  invalid: 'not judged',
  open: 'not run yet',
}
/** Shape and word carry the meaning; colour only repeats it. */
export function Mark({ status }: { status: Status | 'open' }) {
  return (
    <svg className={`mark ${status}`} viewBox="0 0 16 16" role="img" aria-label={names[status]}>
      <title>{names[status]}</title>
      <circle cx="8" cy="8" r="7" />
      {status === 'passed' ? (
        <path d="M4.500 8.300l2.400 2.400 4.600-5" />
      ) : status === 'failed' ? (
        <path d="M5.200 5.200l5.600 5.600M10.800 5.200l-5.600 5.600" />
      ) : status === 'inconclusive' ? (
        <path d="M4.500 8.800c1.200-1.700 2.300-1.700 3.500 0s2.300 1.700 3.500 0" />
      ) : status === 'invalid' ? (
        <path d="M8 4.200v4.600M8 11.400v.1" />
      ) : null}
    </svg>
  )
}
/** Distance to the limit: right of the line is met, left is broken. Full width is the size of the limit itself; small margins are drawn larger than to scale. */
export function Margin({ v }: { v: Verdict }) {
  if (v.relativeMargin == null) return <span className="margin" />
  const r = Math.max(-1, Math.min(1, v.relativeMargin)),
    w = Math.max(2, Math.sqrt(Math.abs(r)) * 34)
  return (
    <svg className={`margin ${v.status}`} viewBox="0 0 80 14" aria-hidden="true">
      <line x1="4" x2="76" y1="7" y2="7" />
      <rect x={r < 0 ? 40 - w : 40} y="4" width={w} height="6" rx="1.500" />
      <line className="limit" x1="40" x2="40" y1="1" y2="13" />
    </svg>
  )
}

export function useSignals() {
  const s = useStore()
  return useMemo(() => {
    const title = (p: string) =>
      p
        .split('/')
        .map((_, i, a) => blockAt(s.doc, a.slice(0, i + 1).join('/'))?.name ?? a[i])
        .join(' / ')
    const term = { ...s.terminals, ...allTerminals(s) },
      run = s.runs.at(-1)
    const list = Object.entries(term).flatMap(([p, t]) =>
      t.outputs
        .filter((o) => o.kind === 'signal')
        .map((o) => ({
          name: `${p}.${o.name}`,
          label: `${title(p)}: ${o.label === o.name && o.name === 'y' ? 'output' : o.label}`,
          unit: o.unit || run?.signals.find((q) => q.name === `${p}.${o.name}`)?.unit || '',
        })),
    )
    return list.sort((a, b) => (a.label < b.label ? -1 : 1))
  }, [s.terminals, s.doc, s.path, s.runs])
}
export const put = (f: (e: Experiment) => Experiment) => {
  const s = useStore.getState()
  s.commit(withExperiment(s.doc, f(experimentOf(s.doc))))
}
const patch = (id: string, p: Partial<Check>) =>
  put((e) => ({
    ...e,
    checks: e.checks.map((c) =>
      c.id === id
        ? (Object.fromEntries(
            Object.entries({ ...c, ...p }).filter(([, v]) => v !== undefined && v !== ''),
          ) as Check)
        : c,
    ),
  }))

function Editor({ c }: { c: Check }) {
  const signals = useSignals(),
    kind = kindOf(c),
    unit = signals.find((q) => q.name === c.signal)?.unit ?? ''
  const opt = (s: string) => (s.trim() === '' ? { ok: undefined } : number()(s))
  const known = !c.signal || !signals.length || signals.some((q) => q.name === c.signal),
    [writing, setWriting] = useState(false),
    formula = !!kind?.signal && !kind.group.startsWith('Stab') && (writing || !known)
  if (!kind) return <p className="quiet">This kind of check can be changed only in the file.</p>
  return (
    <div className="check-form">
      <div className="field">
        <label htmlFor="check-kind">Demand</label>
        <select
          id="check-kind"
          data-testid="check-kind"
          value={c.kind}
          onChange={(e) => {
            const q = KINDS.find((x) => x.kind === e.target.value)!
            patch(c.id, {
              kind: q.kind,
              ...Object.fromEntries(
                ['limit', 'lower', 'upper', 'target', 'tolerance']
                  .filter((f) => !q.fields.some(([x]) => x === f))
                  .map((f) => [f, undefined]),
              ),
              ...(q.signal ? {} : { signal: undefined }),
            })
          }}
        >
          {[...new Set(KINDS.map((q) => q.group))].map((g) => (
            <optgroup key={g} label={g}>
              {KINDS.filter((q) => q.group === g).map((q) => (
                <option key={q.kind} value={q.kind}>
                  {q.label}
                </option>
              ))}
            </optgroup>
          ))}
        </select>
      </div>
      {kind.signal && (
        <div className="field">
          <label htmlFor="check-signal">Signal</label>
          <select
            id="check-signal"
            data-testid="check-signal"
            value={formula ? '=' : (c.signal ?? '')}
            onChange={(e) => {
              setWriting(e.target.value === '=')
              if (e.target.value !== '=') patch(c.id, { signal: e.target.value, unit: undefined })
            }}
          >
            <option value="" disabled>
              Choose…
            </option>
            {!kind.group.startsWith('Stab') && <option value="=">Formula of signals…</option>}
            {!known && !formula && <option value={c.signal}>{c.signal}</option>}
            {signals.map((q) => (
              <option key={q.name} value={q.name}>
                {q.label}
              </option>
            ))}
          </select>
        </div>
      )}
      {formula && (
        <>
          <Field
            label="Formula"
            testId="check-formula"
            value={c.signal ?? ''}
            parse={((v: string) => ({ ok: v.trim() })) as never}
            onCommit={(v) => patch(c.id, { signal: v, unit: undefined })}
          />
          <div className="field">
            <span />
            <select
              aria-label="Add a signal to the formula"
              data-testid="formula-add"
              value=""
              onChange={(e) =>
                patch(c.id, {
                  signal: `${c.signal ? `${c.signal} - ` : ''}${e.target.value}`,
                  unit: undefined,
                })
              }
            >
              <option value="" disabled>
                Add a signal…
              </option>
              {signals.map((q) => (
                <option key={q.name} value={q.name}>
                  {q.label}
                </option>
              ))}
            </select>
          </div>
        </>
      )}
      {c.kind === 'energy' && (
        <div className="field">
          <label htmlFor="check-q">Quantity</label>
          <select
            id="check-q"
            value={String(c.quantity ?? '')}
            onChange={(e) => patch(c.id, { quantity: e.target.value, unit: c.unit ?? 'Wh' })}
          >
            <option value="" disabled>
              Choose…
            </option>
            {[
              ['unserved', 'Demand not served'],
              ['curtailed', 'Generation curtailed'],
              ['loss', 'Losses'],
              ['input', 'Energy in'],
              ['export', 'Exported'],
              ['storedChange', 'Change in stored energy'],
            ].map(([v, l]) => (
              <option key={v} value={v}>
                {l}
              </option>
            ))}
          </select>
        </div>
      )}
      {kind.fields.map(([f, l, u]) => (
        <Field
          key={f}
          label={l}
          testId={`check-${f}`}
          unit={u === 'u' ? (c.kind === 'energy' ? String(c.unit ?? 'Wh') : ((c.unit as string) ?? unit)) : u}
          value={c[f] == null ? '' : String(c[f])}
          parse={opt as never}
          onCommit={(v) => patch(c.id, { [f]: v })}
        />
      ))}
      {!['stable', 'phase_margin', 'gain_margin', 'energy', 'energy_balance'].includes(c.kind) && (
        <div className="pair">
          <Field
            label="From"
            unit="s"
            value={c.from == null ? '' : String(c.from)}
            parse={opt as never}
            onCommit={(v) => patch(c.id, { from: v })}
            testId="check-from"
          />
          <Field
            label="To"
            unit="s"
            value={c.to == null ? '' : String(c.to)}
            parse={opt as never}
            onCommit={(v) => patch(c.id, { to: v })}
            testId="check-to"
          />
        </div>
      )}
    </div>
  )
}

function Finding({ c, v }: { c: Check; v?: Verdict }) {
  const doc = useStore((s) => s.doc),
    result = useStore((s) => s.verification?.result),
    [why, setWhy] = useState<{
      id: string
      message: string
      influences: { parameter: string; helps: string; marginChange: number }[]
    } | null>(null)
  if (!v)
    return (
      <p className="quiet">
        {complete(c) ? 'Run the checks to judge this one.' : 'Fill in the empty fields first.'}
      </p>
    )
  const ce = result?.counterexample
  return (
    <div className="finding">
      <p data-testid="check-message">{v.message}</p>
      {(v.of ?? 1) > 1 && (
        <p className="quiet">
          Met in {v.passedIn} of {v.of} variations.
          {ce?.check === v.id &&
            Object.keys(ce.set).length > 0 &&
            ` Worst: ${Object.entries(ce.set)
              .map(([p, x]) => `${p} = ${typeof x === 'number' ? formatNumber(x, 4) : JSON.stringify(x)}`)
              .join(', ')}.`}
        </p>
      )}
      {v.uncertainty != null && v.margin != null && (
        <p className="quiet">
          Margin {formatNumber(v.margin, 3)}
          {v.unit && ` ${v.unit}`}, numerical uncertainty {formatNumber(v.uncertainty, 2)}.
        </p>
      )}
      {v.status !== 'passed' && v.events.length > 0 && (
        <p className="quiet">
          Just before:{' '}
          {v.events
            .map((e) => `${blockAt(doc, e.block)?.name ?? e.block} ${e.message} at ${formatNumber(e.t, 4)} s`)
            .join('; ')}
          .
        </p>
      )}
      {v.status !== 'passed' && v.blocks.length > 0 && (
        <p className="chain">
          {v.blocks.map((b) => (
            <button key={b} className="link" onClick={() => useStore.getState().locate(b)}>
              {blockAt(doc, b)?.name ?? b}
            </button>
          ))}
        </p>
      )}
      <div className="row">
        {v.signal && (
          <button onClick={() => useStore.getState().showCase(v)} data-testid="show-case">
            Show on a plot
          </button>
        )}
        {v.measured != null && (
          <button
            onClick={async () => {
              const s = useStore.getState()
              try {
                const r = await engine.call<{
                  message: string
                  influences: { parameter: string; helps: string; marginChange: number }[]
                }>('explain', { model: s.doc, file: s.file, check: v.id })
                setWhy({ id: v.id, message: r.message, influences: r.influences })
              } catch (e) {
                s.toast((e as Error).message, 'error')
              }
            }}
          >
            What moves it?
          </button>
        )}
      </div>
      {why?.id === v.id &&
        (why.influences.length ? (
          <table className="mini-table">
            <tbody>
              {why.influences.slice(0, 6).map((q) => (
                <tr key={q.parameter}>
                  <td>{q.parameter}</td>
                  <td>{q.helps}</td>
                  <td className="num">
                    {formatNumber(Math.abs(q.marginChange), 3)}
                    {v.unit && ` ${v.unit}`}
                  </td>
                </tr>
              ))}
            </tbody>
            <caption className="quiet">Which way helps, and how far 5 % moves the margin</caption>
          </table>
        ) : (
          <p className="quiet">None of the numbers in the model changes this value.</p>
        ))}
    </div>
  )
}

function Vary() {
  const doc = useStore((s) => s.doc),
    file = useStore((s) => s.file),
    e = experimentOf(doc),
    [names_, setNames] = useState<{ name: string; value: number }[] | null>(null)
  const load = async () => {
    if (!names_) setNames(await engine.call('scalars', { model: doc, file }).catch(() => []))
  }
  const vary = e.vary ?? {},
    n = Object.keys(vary).length,
    runs = n ? 1 + (n <= 5 ? 2 ** n : 0) + (e.samples ?? 0) : 1
  return (
    <details
      className="vary"
      open={n > 0}
      onToggle={(ev) => (ev.target as HTMLDetailsElement).open && load()}
    >
      <summary>Variations{n > 0 && <span className="quiet"> · {runs} runs</span>}</summary>
      <p className="quiet">Every check must also hold when these values differ from the diagram.</p>
      {Object.entries(vary).map(([k, r]) => (
        <div key={k} className="vary-row">
          <Field
            label={k}
            unit={r.relative != null ? '± %' : ''}
            value={r.relative != null ? String(+(r.relative * 100).toPrecision(6)) : `${r.min} … ${r.max}`}
            parse={number(0) as never}
            onCommit={(v) => put((q) => ({ ...q, vary: { ...q.vary, [k]: { relative: v / 100 } } }))}
          />
          <button
            className="link"
            aria-label={`Stop varying ${k}`}
            onClick={() =>
              put((q) => {
                const { [k]: _gone, ...rest } = q.vary ?? {}
                return { ...q, vary: rest }
              })
            }
          >
            Remove
          </button>
        </div>
      ))}
      <div className="row">
        <select
          aria-label="Vary a value"
          data-testid="vary-add"
          value=""
          onFocus={load}
          onChange={(ev) => {
            const k = ev.target.value
            if (k) put((q) => ({ ...q, vary: { ...q.vary, [k]: { relative: 0.2 } } }))
          }}
        >
          <option value="">Vary a value…</option>
          {(names_ ?? [])
            .filter((q) => !vary[q.name] && q.value !== 0)
            .map((q) => (
              <option key={q.name} value={q.name}>
                {q.name} = {formatNumber(q.value, 4)}
              </option>
            ))}
        </select>
        {n > 0 && (
          <Field
            label="Random samples"
            value={String(e.samples ?? 0)}
            parse={number(0, 5000, true) as never}
            onCommit={(v) => put((q) => ({ ...q, samples: v }))}
          />
        )}
      </div>
    </details>
  )
}

interface Strength {
  status: string
  message: string
  missed: { mistake: string; changed: { signal: string; at: number | null } }[]
  score: number | null
  noEffect: string[]
}
export function ChecksPanel() {
  const doc = useStore((s) => s.doc),
    ver = useStore((s) => s.verification),
    busy = useStore((s) => s.job),
    ready = useStore((s) => s.engine === 'ready'),
    signals = useSignals()
  const e = experimentOf(doc),
    [sel, setSel] = useState<string | null>(null),
    [strong, setStrong] = useState<{ key: string; r: Strength } | null>(null)
  const key = useMemo(() => mathKey(doc) + checkKey(doc), [doc]),
    fresh = ver?.key === key
  const of = (id: string) => (fresh ? ver!.result.checks.find((q) => q.id === id) : undefined)
  const pick =
    e.checks.find((c) => c.id === sel) ??
    e.checks.find((c) => (of(c.id)?.status ?? 'passed') !== 'passed') ??
    e.checks[0]
  const add = (p: Partial<Check> = {}) => {
    const kind = (p.kind as string) ?? 'maximum',
      id = freshCheckId(e, kind)
    put((q) => ({ ...q, checks: [...q.checks, { id, kind, ...p } as Check] }))
    setSel(id)
  }
  const strength = async () => {
    const r = await useStore.getState().work<Strength>('Trying typical mistakes', 'strength', {})
    if (r) setStrong({ key, r })
  }
  if (!e.checks.length)
    return (
      <div className="blank">
        <p>State what this model must do, and have it checked.</p>
        <p className="quiet">
          For example: the speed settles within 2 s, or the current never exceeds 20 A. A run that finishes
          says nothing about either.
        </p>
        <button
          className="primary"
          data-testid="add-check"
          onClick={() => add()}
          disabled={!Object.keys(doc.blocks).length}
        >
          Add a check
        </button>
      </div>
    )
  const todo = e.checks.filter((c) => !complete(c)).length
  return (
    <div className="checks">
      <section className="check-list">
        <div className="row">
          <button
            className="primary"
            data-testid="verify"
            disabled={!ready || !!busy || todo > 0}
            onClick={() => useStore.getState().verify()}
          >
            Run the checks
          </button>
          <button data-testid="add-check" onClick={() => add()}>
            Add
          </button>
          <span className="spacer" />
          {busy ? (
            <span className="quiet" role="status">
              {busy.label}… {Math.round(busy.fraction * 100)} %{' '}
              <button
                className="link"
                onClick={() => engine.call('cancel', { runId: busy.id }).catch(() => {})}
              >
                Stop
              </button>
            </span>
          ) : fresh ? (
            <span className={`verdict ${ver!.result.status}`} data-testid="verdict" role="status">
              {ver!.result.status === 'passed'
                ? 'All checks pass'
                : ver!.result.problems.length
                  ? 'Not judged'
                  : `${ver!.result.checks.filter((q) => q.status === 'passed').length} of ${e.checks.length} pass`}
            </span>
          ) : (
            ver && <span className="stale">Changed since the last check</span>
          )}
        </div>
        {fresh &&
          ver!.result.problems.map((p, i) => (
            <p key={i} className="diag">
              {p.message}
            </p>
          ))}
        <ul>
          {e.checks.map((c) => {
            const v = of(c.id)
            return (
              <li key={c.id} className={pick?.id === c.id ? 'on' : ''}>
                <button
                  onClick={() => setSel(c.id)}
                  aria-current={pick?.id === c.id}
                  data-testid={`check-${c.id}`}
                >
                  <Mark status={complete(c) ? (v?.status ?? 'open') : 'invalid'} />
                  <span className="what">{demand(c, signals.find((q) => q.name === c.signal)?.unit)}</span>
                  {v && (
                    <span className="num">
                      {v.measured != null ? formatNumber(v.measured, 4) : '–'}
                      {v.unit && ` ${v.unit}`}
                    </span>
                  )}
                  {v ? <Margin v={v} /> : <span className="margin" />}
                </button>
              </li>
            )
          })}
        </ul>
        <Vary />
      </section>
      <section className="check-detail">
        {pick && (
          <>
            <Editor key={pick.id} c={pick} />
            <Finding c={pick} v={of(pick.id)} />
            <button
              className="link danger"
              onClick={() => {
                put((q) => ({ ...q, checks: q.checks.filter((c) => c.id !== pick.id) }))
                setSel(null)
              }}
            >
              Remove this check
            </button>
          </>
        )}
      </section>
      <section className="check-strength">
        <h3>Would they notice a mistake?</h3>
        {strong?.key === key ? (
          <>
            <p data-testid="strength">{strong.r.message}</p>
            {strong.r.missed.length > 0 && (
              <ul>
                {strong.r.missed.slice(0, 6).map((q, i) => (
                  <li key={i}>
                    {q.mistake[0].toUpperCase() + q.mistake.slice(1)}
                    {q.changed.signal && (
                      <>
                        {' '}
                        <button
                          className="link"
                          onClick={() => add({ kind: 'maximum', signal: q.changed.signal })}
                        >
                          Check {q.changed.signal}
                        </button>
                      </>
                    )}
                  </li>
                ))}
              </ul>
            )}
          </>
        ) : (
          <>
            <p className="quiet">
              Typical mistakes are made in a copy of the model, one at a time: reversed signs, missing limits,
              unit slips. The checks should notice each one.
            </p>
            <button
              data-testid="strength-run"
              disabled={!fresh || ver!.result.status !== 'passed' || !!busy}
              onClick={strength}
            >
              Try mistakes
            </button>
            {(!fresh || ver!.result.status !== 'passed') && (
              <p className="quiet">All checks have to pass first.</p>
            )}
          </>
        )}
      </section>
    </div>
  )
}
