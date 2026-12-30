// Helpers for the drawings inside blocks: original line art, stroked with the current ink.
import type { ReactNode } from 'react'

/** A drawing on a 24-unit field. */
export const line = (d: string, extra?: ReactNode) => (
  <svg viewBox="0 0 24 24" className="sym" aria-hidden="true">
    <path d={d} />
    {extra}
  </svg>
)
/** A drawing on a 48-unit field, for parts with more detail. */
export const big = (d: string, extra?: ReactNode) => (
  <svg viewBox="0 0 48 48" className="sym big" aria-hidden="true">
    <path d={d} />
    {extra}
  </svg>
)
export const round = (x: number, y: number, r: number) =>
  `M${x - r} ${y}a${r} ${r} 0 1 0 ${2 * r} 0a${r} ${r} 0 1 0 ${-2 * r} 0`
export const spokes = (n: number, r0: number, r1: number, turn = 0) =>
  Array.from({ length: n }, (_, k) => {
    const a = (2 * Math.PI * k) / n + turn,
      c = Math.cos(a),
      s = Math.sin(a),
      f = (v: number) => (24 + v).toFixed(2)
    return `M${f(r0 * c)} ${f(r0 * s)}L${f(r1 * c)} ${f(r1 * s)}`
  }).join('')
export const beads = (n: number, r: number, q: number) => (
  <g className="solid">
    {Array.from({ length: n }, (_, k) => {
      const a = (2 * Math.PI * k) / n
      return (
        <circle key={k} cx={(24 + r * Math.cos(a)).toFixed(2)} cy={(24 + r * Math.sin(a)).toFixed(2)} r={q} />
      )
    })}
  </g>
)
/** A stator with twelve slots around a rotor that tells the machines apart. */
export const machine = (rotor: ReactNode) =>
  big(
    round(24, 24, 21) + spokes(12, 15.5, 18.5),
    <>
      <path d={round(24, 24, 13)} className="faint" />
      {rotor}
    </>,
  )
export const Frac = ({ a, b }: { a: ReactNode; b: ReactNode }) => (
  <span className="frac">
    <span>{a}</span>
    <span>{b}</span>
  </span>
)
