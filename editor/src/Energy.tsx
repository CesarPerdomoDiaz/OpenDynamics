import { useEffect, useState } from 'react'
import { currentRun, useStore } from './store'
import { blockAt, formatNumber } from './doc'
import { engine } from './api'
import type { Ledger, Run } from './types'

const scale = (j: number): [number, string] =>
  Math.abs(j) >= 3.6e6 ? [3.6e6, 'kWh'] : Math.abs(j) >= 3600 ? [3600, 'Wh'] : [1, 'J']
interface Report {
  rows: { key: string; label: string; unit: string }[]
  values: Record<string, number | null>
  notes: string[]
}

export function EnergyPanel() {
  const run = useStore(currentRun),
    runs = useStore((s) => s.runs),
    doc = useStore((s) => s.doc)
  const [reports, setReports] = useState<Record<string, Report>>({})
  const ids = runs.map((r) => r.runId).join()
  useEffect(() => {
    let on = true
    Promise.all(
      runs.map((r) =>
        engine
          .call<Report>('report', { runId: r.runId })
          .then((q) => [r.runId, q] as const)
          .catch(() => null),
      ),
    ).then((q) => on && setReports(Object.fromEntries(q.filter((x) => !!x))))
    return () => {
      on = false
    }
  }, [ids])
  const L = run?.ledger as Ledger | undefined
  if (!run)
    return (
      <div className="blank">
        <p>Run the model to see where the energy went.</p>
      </div>
    )
  if (!L?.flows)
    return (
      <div className="blank">
        <p>No block in this model reports energy.</p>
      </div>
    )
  const [k, u] = scale(Math.max(L.input, L.served, L.throughput / 4))
  // rounding errors of the sums are no energy
  const f = (v: number) => formatNumber(Math.abs(v) < 1e-9 * L.throughput ? 0 : v / k, 5),
    nm = (b: string) => {
      const [made, path] = b.split('@')[0].split('#') // shafts, nodes and circuits are made by the compiler and named after one of their blocks
      return path
        ? `${{ shaft: 'Shaft', node: 'Node', circuit: 'Circuit' }[made] ?? made} of ${blockAt(doc, path)?.name ?? path}`
        : (blockAt(doc, b)?.name ?? b)
    }
  const side = (role: string) =>
    L.flows.filter((q) => q.role === role && Math.abs(q.energy) > 1e-12 * L.throughput)
  const Row = ({ a, b, cls }: { a: string; b: number; cls?: string }) => (
    <tr className={cls}>
      <td>{a}</td>
      <td className="num">{f(b)}</td>
    </tr>
  )
  return (
    <div className="energy" data-testid="ledger">
      <section>
        <h3>Energy balance [{u}]</h3>
        <table className="mini-table">
          <tbody>
            {side('input').map((q, i) => (
              <Row key={'i' + i} a={`${nm(q.block)} — ${q.name}`} b={q.energy} />
            ))}
            <Row a="Energy in" b={L.input} cls="sum" />
            {side('served').map((q, i) => (
              <Row key={'s' + i} a={`${nm(q.block)} — ${q.name}`} b={-q.energy} />
            ))}
            {side('export').map((q, i) => (
              <Row key={'e' + i} a={`${nm(q.block)} — ${q.name}`} b={-q.energy} />
            ))}
            {side('loss').map((q, i) => (
              <Row key={'l' + i} a={`${nm(q.block)} — ${q.name}`} b={-q.energy} />
            ))}
            {L.stores.map((q, i) => (
              <Row key={'t' + i} a={`${nm(q.block)} — change in ${q.name} energy`} b={-q.change} />
            ))}
            <Row a="Unaccounted" b={L.mismatch} cls="sum" />
          </tbody>
        </table>
        <p className="quiet">
          Residual {formatNumber(L.relativeResidual, 2)} of the energy handled. Outflows and increases in
          storage are negative.
        </p>
      </section>
      <section>
        <h3>Outside the balance [{u}]</h3>
        <table className="mini-table">
          <tbody>
            <Row a="Demand not served" b={L.unserved} />
            <Row a="Generation curtailed" b={L.curtailed} />
          </tbody>
        </table>
        {Object.keys(reports).length > 0 && <Compare runs={runs} reports={reports} />}
      </section>
    </div>
  )
}
function Compare({ runs, reports }: { runs: Run[]; reports: Record<string, Report> }) {
  const have = runs.filter((r) => reports[r.runId]?.rows.length)
  if (!have.length) return null
  const rows = [...new Map(have.flatMap((r) => reports[r.runId].rows).map((q) => [q.key, q])).values()]
  return (
    <>
      <h3>{have.length > 1 ? 'Comparison' : 'Figures'}</h3>
      <table className="mini-table compare">
        <thead>
          <tr>
            <th />
            {have.map((r) => (
              <th key={r.runId}>{r.label}</th>
            ))}
          </tr>
        </thead>
        <tbody>
          {rows.map((q) => (
            <tr key={q.key}>
              <td>
                {q.label}
                {q.unit && ` [${q.unit}]`}
              </td>
              {have.map((r) => (
                <td key={r.runId} className="num">
                  {formatNumber(reports[r.runId].values[q.key] ?? NaN, 5)}
                </td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
      {[...new Set(have.flatMap((r) => reports[r.runId].notes))].map((n) => (
        <p key={n} className="quiet">
          {n}
        </p>
      ))}
    </>
  )
}
