// Time plots on uPlot. One unit per plot; cursors, zoom and markers are shared between plots.
import { useEffect, useMemo, useRef, useState } from 'react'
import uPlot from 'uplot'
import { engine } from './api'
import { useStore } from './store'
import { formatNumber } from './doc'
import type { Run, Signal, Trace } from './types'

export const palette = {
  light: ['#257de0', '#f47230', '#00b894', '#f2a600', '#ee7fac', '#008a17', '#6a4ce2', '#ec4647'],
  dark: ['#338ced', '#e76624', '#00a888', '#d28e05', '#e24d8b', '#0aac23', '#9887ef', '#eb6263'],
}
const dashes: (number[] | undefined)[] = [undefined, [8, 4], [2, 3], [10, 3, 2, 3], [14, 5]]

export interface Range {
  a: number
  b: number
}
export interface Line {
  key: string
  run: Run
  signal: Signal
  color: string
  dash?: number[]
  label: string
}

/** Colour identifies the signal; with one signal it identifies the run instead. Never the position in a filtered list. */
export function linesFor(runs: Run[], names: string[], theme: 'light' | 'dark', slots: string[]): Line[] {
  const single = names.length === 1
  return runs.flatMap((run) =>
    names.flatMap((n) => {
      const signal = run.signals.find((s) => s.name === n)
      if (!signal) return []
      const slot = single ? run.slot : slots.indexOf(n)
      return [
        {
          key: run.runId + n,
          run,
          signal,
          color: palette[theme][slot % 8],
          dash: single ? (slot >= 8 ? dashes[1] : undefined) : dashes[run.slot % dashes.length],
          label: single ? run.label : signal.label + (runs.length > 1 ? ` — ${run.label}` : ''),
        },
      ]
    }),
  )
}

export function useTraces(lines: Line[], range: Range | null) {
  const [data, setData] = useState<Record<string, Trace>>({})
  const want = JSON.stringify([lines.map((l) => l.key), range])
  useEffect(() => {
    let live = true
    const by = new Map<string, string[]>()
    lines.forEach((l) => by.set(l.run.runId, [...(by.get(l.run.runId) ?? []), l.signal.name]))
    Promise.all(
      [...by].map(([runId, signals]) =>
        engine
          .call<Trace>('trace', {
            runId,
            signals: [...new Set(signals)],
            t0: range?.a ?? null,
            t1: range?.b ?? null,
            points: 3000,
          })
          .catch(() => null),
      ),
    ).then((ts) => {
      if (live) setData(Object.fromEntries(ts.filter((t): t is Trace => !!t).map((t) => [t.runId, t])))
    })
    return () => {
      live = false
    }
  }, [want])
  return data
}

const stepped = uPlot.paths.stepped!({ align: 1 }),
  linear = uPlot.paths.linear!()
const css = (n: string) => getComputedStyle(document.documentElement).getPropertyValue(n).trim()

export function TimePlot({
  lines,
  range,
  onRange,
  height,
  title,
  syncKey = 'od',
}: {
  lines: Line[]
  range: Range | null
  onRange: (r: Range | null) => void
  height: number
  title?: string
  syncKey?: string
}) {
  const theme = useStore((s) => s.theme),
    cursor = useStore((s) => s.cursor)
  const data = useTraces(lines, range)
  const host = useRef<HTMLDivElement>(null),
    plot = useRef<uPlot | null>(null)
  const [width, setWidth] = useState(0),
    [hover, setHover] = useState<number | null>(null)
  const marks = useRef(cursor)
  marks.current = cursor
  const unit = lines[0]?.signal.unit ?? ''

  useEffect(() => {
    const ro = new ResizeObserver((e) => setWidth(Math.floor(e[0].contentRect.width)))
    ro.observe(host.current!)
    return () => ro.disconnect()
  }, [])

  // Runs have their own time stamps, so each line is a separate table joined for the shared cursor.
  const joined = useMemo(() => {
    const tables = lines.map((l) => {
      const t = data[l.run.runId]
      const k = t?.signals.indexOf(l.signal.name) ?? -1
      return t && k >= 0 ? ([t.t, t.v[k]] as [number[], number[]]) : null
    })
    if (!lines.length || tables.some((t) => !t)) return null
    const sameT = tables.every((t) => t![0] === tables[0]![0])
    if (sameT) return { x: tables[0]![0], ys: tables.map((t) => t![1]) }
    const x = [...new Set(tables.flatMap((t) => t![0]))].sort((a, b) => a - b)
    const pos = new Map(x.map((v, i) => [v, i]))
    return {
      x,
      ys: tables.map((t) => {
        const y: (number | null | undefined)[] = new Array(x.length).fill(undefined)
        t![0].forEach((v, i) => {
          y[pos.get(v)!] = t![1][i]
        })
        return y as number[]
      }),
    }
  }, [data, lines])

  const spec = JSON.stringify([lines.map((l) => [l.key, l.color, l.dash]), unit, theme, height])
  useEffect(() => {
    if (!width || !joined) return
    const ink = css('--ink-2'),
      grid = css('--grid'),
      axis = css('--axis')
    const font = '12px "IBM Plex Sans Variable", sans-serif'
    const opts: uPlot.Options = {
      width,
      height,
      legend: { show: false },
      padding: [12, 28, 0, 0],
      cursor: {
        sync: { key: syncKey, setSeries: false },
        drag: { x: true, y: false, setScale: false },
        points: { size: 7 },
        focus: { prox: -1 },
      },
      scales: {
        x: { time: false },
        y: {
          range: (_u, lo, hi) => {
            if (lo == null || !Number.isFinite(lo)) return [0, 1]
            const s = hi - lo,
              m = Math.max(Math.abs(lo), Math.abs(hi))
            if (s <= 1e-9 * Math.max(m, 1e-9))
              return [lo - Math.max(0.1 * m, 0.5), hi + Math.max(0.1 * m, 0.5)]
            return [lo - 0.06 * s, hi + 0.06 * s]
          },
        },
      },
      axes: [
        {
          stroke: ink,
          font,
          grid: { stroke: grid, width: 1 },
          ticks: { stroke: axis, width: 1, size: 5 },
          border: { show: true, stroke: axis, width: 1 },
          size: 34,
          values: (_u, v) => v.map((q) => formatNumber(q)),
        },
        {
          stroke: ink,
          font,
          grid: { stroke: grid, width: 1 },
          ticks: { show: false },
          size: 62,
          values: (_u, v) => v.map((q) => formatNumber(q)),
        },
      ],
      series: [
        {},
        ...lines.map(
          (l) =>
            ({
              stroke: l.color,
              width: 2,
              dash: l.dash,
              spanGaps: true,
              points: { show: false },
              paths: l.signal.discrete || l.signal.clock > 0 ? stepped : linear,
            }) as uPlot.Series,
        ),
      ],
      hooks: {
        setSelect: [
          (u) => {
            if (u.select.width > 4) {
              onRange({
                a: u.posToVal(u.select.left, 'x'),
                b: u.posToVal(u.select.left + u.select.width, 'x'),
              })
            }
            u.setSelect({ left: 0, width: 0, top: 0, height: 0 }, false)
          },
        ],
        setCursor: [
          (u) =>
            setHover(u.cursor.left != null && u.cursor.left >= 0 ? u.posToVal(u.cursor.left, 'x') : null),
        ],
        draw: [
          (u) => {
            const c = u.ctx,
              r = devicePixelRatio
            c.save()
            ;(['a', 'b'] as const).forEach((k) => {
              const v = marks.current[k]
              if (v == null || v < u.scales.x.min! || v > u.scales.x.max!) return
              const px = u.valToPos(v, 'x', true)
              c.strokeStyle = css('--ink')
              c.lineWidth = r
              c.setLineDash([4 * r, 3 * r])
              c.beginPath()
              c.moveTo(px, u.bbox.top)
              c.lineTo(px, u.bbox.top + u.bbox.height)
              c.stroke()
              c.fillStyle = css('--ink')
              c.font = `600 ${11 * r}px "IBM Plex Sans Variable", sans-serif`
              c.fillText(k.toUpperCase(), px + 3 * r, u.bbox.top + 11 * r)
            })
            c.restore()
          },
        ],
      },
    }
    const u = new uPlot(opts, [joined.x, ...joined.ys] as uPlot.AlignedData, host.current!)
    if (range) u.setScale('x', { min: range.a, max: range.b })
    plot.current = u
    const over = u.over
    let down = 0
    const press = (e: MouseEvent) => {
      down = e.clientX
    }
    const click = (e: MouseEvent) => {
      if (Math.abs(e.clientX - down) > 4 || e.detail > 1) return
      const v = u.posToVal(e.clientX - over.getBoundingClientRect().left, 'x'),
        s = useStore.getState()
      s.set({ cursor: e.shiftKey ? { ...s.cursor, b: v } : { ...s.cursor, a: v } })
    }
    const dbl = () => onRange(null)
    over.addEventListener('mousedown', press)
    over.addEventListener('click', click)
    over.addEventListener('dblclick', dbl)
    return () => {
      u.destroy()
      plot.current = null
    }
  }, [spec, width, joined])
  useEffect(() => {
    plot.current?.redraw(false)
  }, [cursor])

  const at = (k: number, t: number | null): number | null => {
    if (t == null || !joined) return null
    const src = data[lines[k].run.runId],
      j = src?.signals.indexOf(lines[k].signal.name) ?? -1
    if (!src || j < 0 || !src.t.length) return null
    let lo = 0,
      hi = src.t.length - 1
    while (hi - lo > 1) {
      const m = (lo + hi) >> 1
      src.t[m] <= t ? (lo = m) : (hi = m)
    }
    if (t >= src.t[hi]) return src.v[j][hi]
    const [a, b] = [src.t[lo], src.t[hi]]
    return lines[k].signal.discrete || b === a
      ? src.v[j][lo]
      : src.v[j][lo] + ((src.v[j][hi] - src.v[j][lo]) * (t - a)) / (b - a)
  }
  const two = cursor.a != null && cursor.b != null
  const last = joined?.x.at(-1) ?? null
  const show = hover ?? cursor.a ?? last
  return (
    <figure className="plot" data-testid="plot">
      {title && (
        <figcaption>
          {title}
          {unit && <span className="quiet"> [{unit}]</span>}
        </figcaption>
      )}
      <div className="plot-row">
        <div className="plot-host" ref={host} style={{ height }}>
          {!joined && <div className="quiet center">Loading traces…</div>}
        </div>
        <table className="readout">
          <thead>
            <tr>
              <th scope="col">Signal</th>
              {two ? (
                <>
                  <th>A</th>
                  <th>B</th>
                  <th>B − A</th>
                </>
              ) : (
                <th>
                  {hover == null && cursor.a == null
                    ? 'end'
                    : show != null
                      ? `t = ${formatNumber(show, 4)} s`
                      : ''}
                </th>
              )}
            </tr>
          </thead>
          <tbody>
            {lines.map((l, k) => {
              const a = at(k, cursor.a),
                b = at(k, cursor.b)
              return (
                <tr key={l.key}>
                  <td>
                    <button
                      className="key"
                      title={`Find ${l.signal.label} in the diagram`}
                      onClick={() => useStore.getState().locate(l.signal.path)}
                    >
                      <svg width="18" height="8" aria-hidden="true">
                        <line
                          x1="0"
                          y1="4"
                          x2="18"
                          y2="4"
                          stroke={l.color}
                          strokeWidth="2.500"
                          strokeDasharray={l.dash?.join(' ')}
                        />
                      </svg>
                      {l.label}
                    </button>
                  </td>
                  {two ? (
                    <>
                      <td>{formatNumber(a ?? NaN)}</td>
                      <td>{formatNumber(b ?? NaN)}</td>
                      <td>{formatNumber((b ?? NaN) - (a ?? NaN))}</td>
                    </>
                  ) : (
                    <td>{formatNumber(at(k, show) ?? NaN)}</td>
                  )}
                </tr>
              )
            })}
          </tbody>
        </table>
      </div>
    </figure>
  )
}
