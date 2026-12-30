import { useEffect, useState } from 'react'
import { useStore } from './store'
import { formatNumber } from './doc'
import { Mark } from './Checks'
import type { Change, Proposal, Verification } from './demands'

/** Checks before and after, side by side. What became worse stands first. */
function Evidence({ before, after }: { before: Verification | null; after: Verification | null }) {
  if (!after)
    return (
      <p className="diag warning">
        <strong>No evidence.</strong> Neither your diagram nor the proposal states any checks.
      </p>
    )
  const rank = { invalid: 3, failed: 3, inconclusive: 2, passed: 1 },
    was = (id: string) => before?.checks.find((c) => c.id === id)
  const rows = [...after.checks].sort(
    (a, b) =>
      rank[b.status] -
      rank[was(b.id)?.status ?? 'invalid'] -
      (rank[a.status] - rank[was(a.id)?.status ?? 'invalid']),
  )
  return (
    <table className="mini-table evidence" data-testid="evidence">
      <thead>
        <tr>
          <th>Check</th>
          <th>Now</th>
          <th>Proposed</th>
        </tr>
      </thead>
      <tbody>
        {rows.map((c) => {
          const p = was(c.id),
            worse = p && rank[c.status] > rank[p.status]
          return (
            <tr key={c.id} className={worse ? 'worse' : ''} title={c.message}>
              <td>
                {c.id}
                {worse && <strong> got worse</strong>}
              </td>
              {[p, c].map((q, i) => (
                <td key={i}>
                  {q ? (
                    <>
                      <Mark status={q.status} /> {q.measured != null ? formatNumber(q.measured, 4) : '–'}{' '}
                      {q.unit}
                    </>
                  ) : (
                    '–'
                  )}
                </td>
              ))}
            </tr>
          )
        })}
      </tbody>
    </table>
  )
}

export function ReviewPanel({ p }: { p: Proposal }) {
  const s = useStore(),
    side = s.preview?.side ?? 'proposed',
    real = p.changes.filter((c) => !c.cosmetic)
  const [off, setOff] = useState<Set<string>>(new Set()),
    [note, setNote] = useState(''),
    [conflicts, setConflicts] = useState<{ theirs: string; message: string }[]>([])
  useEffect(() => {
    setOff(new Set())
    setNote('')
    setConflicts([])
  }, [p.id])
  const part = off.size > 0,
    tampered = p.changes.find((c) => c.kind === 'checks')
  const decide = async (d: 'accepted' | 'rejected') => {
    const r = await s.decide(
      p.id,
      d,
      part ? p.changes.filter((c) => !off.has(c.key)).map((c) => c.key) : null,
      note,
    )
    if (r) setConflicts(r)
  }
  const row = (c: Change) => (
    <li key={c.key + c.text}>
      <label>
        <input
          type="checkbox"
          checked={!off.has(c.key)}
          onChange={(e) => {
            const n = new Set(off)
            e.target.checked ? n.delete(c.key) : n.add(c.key)
            setOff(n)
          }}
        />
        {c.text}
      </label>
    </li>
  )
  return (
    <aside className="inspector review" aria-label="Proposed change" data-testid="review">
      <div className="inspector-body">
        <h2>Proposed by {p.author}</h2>
        <p data-testid="intent">{p.intent}</p>
        <div className="segmented" role="group" aria-label="Diagram shown">
          {(
            [
              ['now', 'Now'],
              ['proposed', 'Proposed'],
            ] as const
          ).map(([v, l]) => (
            <button key={v} aria-pressed={side === v} data-testid={`side-${v}`} onClick={() => s.look(p, v)}>
              {l}
            </button>
          ))}
        </div>
        {tampered && (
          <div className="diag" data-testid="tampered">
            <strong>This changes your checks.</strong>
            <p>{(tampered.changes ?? []).map((q) => q.message).join(' ') || tampered.text}</p>
          </div>
        )}
        <h3>Changes</h3>
        <ul className="changes">{real.map(row)}</ul>
        {p.changes.length > real.length && (
          <p className="quiet">
            And {p.changes.length - real.length} change{p.changes.length - real.length > 1 ? 's' : ''} to
            names or positions.
          </p>
        )}
        <h3>Your checks</h3>
        <Evidence before={p.before} after={p.after} />
        {part && (
          <p className="quiet">
            The figures are for the whole proposal. The part you selected is checked again when you accept it.
          </p>
        )}
        {p.after && p.after.checks.some((c) => c.status !== 'passed') && (
          <p className="quiet">{p.after.checks.find((c) => c.status !== 'passed')!.message}</p>
        )}
        <button onClick={() => s.compareProposal(p)} data-testid="compare-runs">
          Compare on the plots
        </button>
        {conflicts.map((c, i) => (
          <div key={i} className="diag">
            <strong>You changed the same thing.</strong>
            <p>
              {c.theirs} {c.message}
            </p>
          </div>
        ))}
        <div className="field wide">
          <label htmlFor="review-note">Note to the agent</label>
          <textarea id="review-note" rows={2} value={note} onChange={(e) => setNote(e.target.value)} />
        </div>
        <div className="decide">
          <div className="row">
            <button
              className="primary"
              data-testid="accept"
              disabled={off.size === p.changes.length}
              onClick={() => decide('accepted')}
            >
              {part ? 'Accept selected' : 'Accept'}
            </button>
            <button data-testid="reject" onClick={() => decide('rejected')}>
              Reject
            </button>
            <span className="spacer" />
            <button className="link" onClick={() => s.look(null)}>
              Later
            </button>
          </div>
          <p className="quiet">Accepting is one step that you can undo.</p>
        </div>
      </div>
    </aside>
  )
}
