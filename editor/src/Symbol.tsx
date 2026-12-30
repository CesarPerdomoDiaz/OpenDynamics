// Drawings inside blocks. All original line art on a 24-unit field, stroked with the current ink.
import type { ReactNode } from 'react'
import type { Block, BlockType, Json } from './types'
import { formatNumber, matrixText } from './doc'

const line = (d: string, extra?: ReactNode) => (
  <svg viewBox="0 0 24 24" className="sym" aria-hidden="true">
    <path d={d} />
    {extra}
  </svg>
)
const axes = <path d="M4 3v17h17" className="faint" />
const art: Record<string, ReactNode> = {
  step: line('M4 17h8V7h9', axes),
  ramp: line('M4 18h5l11-12', axes),
  sine: line('M3 12c3-10 6-10 9 0s6 10 9 0'),
  pulse: line('M3 17V8h5v9h5V8h5v9h3'),
  profile: line('M4 15h4V9h4v8h4V6h4', axes),
  noise: line('M3 12l2-5 2 9 2-7 2 5 2-9 2 11 2-6 2 3 2-3'),
  saturation: line('M4 18h4l8-12h4', <path d="M12 3v18M3 12h18" className="faint" />),
  deadzone: line('M4 19l4-7h8l4-7', <path d="M12 3v18M3 12h18" className="faint" />),
  relay: line('M4 17h11V7h5M9 17V7h6', <path d="M3 12h18" className="faint" />),
  zoh: line('M4 18v-4h4v-4h4V7h4v3h4', axes),
  switch: line('M2 7h6M2 17h6M16 12h6M8 7l8 5', <path d="M12 3v4" className="faint" />),
  lookup: line('M4 18l5-3 4-8 7-2', axes),
  ratelimit: line('M4 18h3L15 6h5', <path d="M7 18V6h8" className="faint" />),
  delay: line('M4 17V8h4v9M14 17V8h4v9M10 5h4M12.500 3.500L14 5l-1.500 1.500'),
  cartpole: line('M4 15h12v4H4zM10 15l5-11M2 21.500h20', <circle cx="15" cy="4" r="2" className="solid" />),
  scope: line('M4 5h16v14H4zM6 14c2-7 4-7 6-2s4 3 6-3'),
  motor: line('M12 4a8 8 0 100 16 8 8 0 000-16M8 15V9l4 4 4-4v6'),
  pendulum: line('M12 20L17 6M7 20h10', <circle cx="17" cy="6" r="2.500" className="solid" />),
  resistor: line('M1 12h4l1.500-4 3 8 3-8 3 8 3-8 1.500 4h4'),
  capacitor: line('M1 12h9M10 5v14M14 5v14M14 12h9'),
  inductor: line('M1 12h3c0-5 5-5 5 0 0-5 5-5 5 0 0-5 5-5 5 0h4'),
  vsource: line('M1 12h4M19 12h4M12 5a7 7 0 100 14 7 7 0 000-14M7.500 12h3M9 10.500v3M14 12h3'),
  isource: line('M1 12h4M19 12h4M12 5a7 7 0 100 14 7 7 0 000-14M16 12H8l3-2.500M8 12l3 2.500'),
  voltmeter: line('M1 12h4M19 12h4M12 5a7 7 0 100 14 7 7 0 000-14M9 9l3 6 3-6'),
  ammeter: line('M1 12h4M19 12h4M12 5a7 7 0 100 14 7 7 0 000-14M9 15l3-6 3 6M10 13h4'),
  ground: line('M12 2v7M4 9h16M7.500 13.500h9M10.500 18h3'),
  battery: line('M4 7h15v10H4zM19 10h2v4h-2M8 10v4M6 12h4M13 12h3'),
  supercap: line('M4 12h5M9 5v14M13 5c3 4 3 10 0 14M14.500 12H20'),
  load: line('M12 3v10M8 9l4 4 4-4M5 20h14M5 16h14'),
  generator: line('M12 4a8 8 0 100 16 8 8 0 000-16M8 12c1.500-4 2.700-4 4 0s2.500 4 4 0'),
  solar: line(
    'M4 19l3-11h10l3 11zM10 8l-1 11M14 8l1 11M5.500 13.500h13M12 5V2M6 5L4.500 3.500M18 5l1.500-1.500',
  ),
  grid: line('M12 3L7 21M12 3l5 18M6 8h12M5 12h14M9 14l6 5M15 14l-6 5'),
  converter: line('M4 5h16v14H4zM4 19L20 5M7 9h4M15 14c.7-1.500 1.300-1.500 2 0s1.300 1.500 2 0'),
  store: line('M5 7c0-4 14-4 14 0v10c0 4-14 4-14 0zM5 7c0 4 14 4 14 0M5 12c0 4 14 4 14 0'),
  drive: line('M3 6h8v12H3zM3 18l8-12M11 12h3M18 8a4 4 0 100 8 4 4 0 000-8'),
  ems: line('M12 3v5M12 8l-7 5M12 8l7 5M12 8v5M3 13h5v5H3zM9.500 13h5v5h-5zM16 13h5v5h-5z'),
}

// ---- machines, three-phase parts, shafts and vehicles, on a 48-unit field
const big = (d: string, extra?: ReactNode) => (
  <svg viewBox="0 0 48 48" className="sym big" aria-hidden="true">
    <path d={d} />
    {extra}
  </svg>
)
const round = (x: number, y: number, r: number) =>
  `M${x - r} ${y}a${r} ${r} 0 1 0 ${2 * r} 0a${r} ${r} 0 1 0 ${-2 * r} 0`
const spokes = (n: number, r0: number, r1: number, turn = 0) =>
  Array.from({ length: n }, (_, k) => {
    const a = (2 * Math.PI * k) / n + turn,
      c = Math.cos(a),
      s = Math.sin(a),
      f = (v: number) => (24 + v).toFixed(2)
    return `M${f(r0 * c)} ${f(r0 * s)}L${f(r1 * c)} ${f(r1 * s)}`
  }).join('')
const beads = (n: number, r: number, q: number) => (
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
const machine = (rotor: ReactNode) =>
  big(
    round(24, 24, 21) + spokes(12, 15.5, 18.5),
    <>
      <path d={round(24, 24, 13)} className="faint" />
      {rotor}
    </>,
  )
Object.assign(art, {
  induction: machine(beads(10, 9.5, 1.5)),
  woundrotor: machine(
    <>
      <path d={round(24, 24, 9) + spokes(6, 5, 9)} />
      <path d={round(24, 24, 3)} />
    </>,
  ),
  pmsm: machine(
    <path
      d={[45, 135, 225, 315]
        .map((g) => {
          const a = (g * Math.PI) / 180,
            c = Math.cos(a),
            s = Math.sin(a),
            p = (u: number, v: number) =>
              `${(24 + u * c - v * s).toFixed(2)} ${(24 + u * s + v * c).toFixed(2)}`
          return `M${p(8.5, -5.5)}L${p(8.5, 5.5)}`
        })
        .join('')}
      className="heavy"
    />,
  ),
  reluctance: machine(
    <path
      d={[0, 1, 2, 3]
        .map((k) =>
          [6.5, 9.5]
            .map((r) => {
              const g = (k * Math.PI) / 2,
                p = (a: number, q: number) =>
                  `${(24 + q * Math.cos(g + a)).toFixed(2)} ${(24 + q * Math.sin(g + a)).toFixed(2)}`
              const w = r === 6.5 ? 0.3 : 0.52
              return `M${p(-w, 11.5)}Q${p(0, r === 6.5 ? 7.5 : 2.5)} ${p(w, 11.5)}`
            })
            .join(''),
        )
        .join('')}
    />,
  ),
  synchronous: machine(<path d="M20 20v-8.500h8V20h8.500v8H28v8.500h-8V28h-8.500v-8z" />),
  dcmachine: big(
    round(24, 24, 17),
    <>
      <path d="M20 3h8v6h-8zM20 39h8v6h-8z" className="solid" />
      <path d="M16 21h16M16 27h5M24 27h2.500M29.500 27H32" />
    </>,
  ),
  turbine: big(
    'M24 22L22.500 46h3L24 22',
    <>
      <path d="M24 19c-3-5-3-11 0-17 2 6 2 12 0 17zM25.700 22c5.500-.500 11 2.500 14.500 8-6-1.500-11.500-4-14.500-8zM22.300 22c-3 4-8.500 6.500-14.500 8 3.500-5.500 9-8.500 14.500-8z" />
      <circle cx="24" cy="21" r="2" className="solid" />
    </>,
  ),
  flywheel: big(round(24, 24, 19) + round(24, 24, 14) + spokes(5, 4, 14, -Math.PI / 2) + round(24, 24, 4)),
  gear: big(
    round(17, 24, 9) +
      round(35, 24, 5) +
      Array.from({ length: 10 }, (_, k) => {
        const a = (k * Math.PI) / 5
        return `M${(17 + 9 * Math.cos(a)).toFixed(2)} ${(24 + 9 * Math.sin(a)).toFixed(2)}L${(17 + 12 * Math.cos(a)).toFixed(2)} ${(24 + 12 * Math.sin(a)).toFixed(2)}`
      }).join('') +
      Array.from({ length: 6 }, (_, k) => {
        const a = (k * Math.PI) / 3 + 0.5
        return `M${(35 + 5 * Math.cos(a)).toFixed(2)} ${(24 + 5 * Math.sin(a)).toFixed(2)}L${(35 + 8 * Math.cos(a)).toFixed(2)} ${(24 + 8 * Math.sin(a)).toFixed(2)}`
      }).join(''),
    <>
      <circle cx="17" cy="24" r="2" className="solid" />
      <circle cx="35" cy="24" r="1.500" className="solid" />
    </>,
  ),
  spring: big('M2 24h7M39 24h7M9 12v24M39 12v24M9 17h4l3-5 5 10 5-10 5 10 3-5h5M9 31h11M20 27v8h9M26 31h13'),
  torque: big('M38 15a17 17 0 10 2 15M40 6v10H30', <circle cx="24" cy="24" r="3" className="solid" />),
  fan: big(
    round(24, 24, 20),
    <>
      <path d="M24 21c-6-3-7-10-2-15 5 3 6 10 2 15zM26.500 25.500c5.500-3.500 12-.500 14 6-5.500 2.500-11.500 0-14-6zM21.500 25.500c-.500 6.500-6 10.500-12.500 9 0-6 6-10 12.500-9z" />
      <circle cx="24" cy="24" r="2.500" className="solid" />
    </>,
  ),
  gauge: big(
    'M6 33a18 18 0 1136 0zM24 33l9-12M10 28l3 1M15 20l2 2M24 16v3M38 28l-3 1',
    <circle cx="24" cy="33" r="2" className="solid" />,
  ),
  acgrid: big(
    [11, 24, 37].map((y) => round(17, y, 5.5)).join('') +
      'M11.500 11H5v26h6.500M5 24h6.500M22.500 11H43M22.500 24H43M22.500 37H43',
    <path d={[11, 24, 37].map((y) => `M14 ${y}c1-2.500 2-2.500 3 0s2 2.500 3 0`).join('')} />,
  ),
  line: big(
    [10, 24, 38]
      .map((y) => `M1 ${y}h7v-3h11v6H8v-3M19 ${y}h5c0-5 5-5 5 0 0-5 5-5 5 0 0-5 5-5 5 0h8`)
      .join(''),
  ),
  transformer: big(
    round(18, 24, 12) + round(30, 24, 12) + 'M1 24h5M42 24h5',
    <>
      <path d="M13 21l3 3 3-3M16 24v4" className="faint" />
      <path d="M29 27l3.500-6 3.500 6z" className="faint" />
    </>,
  ),
  acload: big(
    'M24 1v6M12 7h24M12 7v5M24 7v5M36 7v5M9 12h6v16H9zM21 12h6v16h-6zM33 12h6v16h-6zM12 28v8h24v-8M24 28v14M18 42h12',
  ),
  acbank: big(
    'M24 1v6M12 7h24M12 7v11M24 7v11M36 7v11M7.500 18h9M19.500 18h9M31.500 18h9M7.500 23h9M19.500 23h9M31.500 23h9M12 23v12h24V23M24 23v19M18 42h12',
  ),
  inverter: big('M4 6h40v36H4zM4 42L44 6M10 14h11M10 19h4M17 19h4', <path d="M26 34c2-6 4-6 6 0s4 6 6 0" />),
  cycle: big('M5 4v39h39', <path d="M7 40h4l4-13h6l3 13h3l5-25h6l4 25" />),
  car: big(
    'M4 33v-7l6-2 6-9h15l7 9 6 2v7h-4M31 33H17M9 33H4M17 24h20M24 15v9' + round(13, 33, 4) + round(35, 33, 4),
    <path d="M25 27l-4 4h5l-3 4" className="accent" />,
  ),
  pedals: big('M9 6l6 26h10L19 6zM12 17h9M14 25h9M31 6v30h9V6zM31 14h9M31 21h9M31 28h9M4 43h40'),
})

const superscript = (n: number) => (n === 1 ? '' : <sup>{n}</sup>)
function Poly({ v, s }: { v: number[]; s: string }) {
  const c = v.slice(v.findIndex((x) => x !== 0))
  const parts: ReactNode[] = []
  c.forEach((a, i) => {
    if (a === 0) return
    const k = c.length - 1 - i,
      mag = Math.abs(a) === 1 && k ? '' : formatNumber(Math.abs(a), 3)
    parts.push(
      <span key={i}>
        {parts.length ? (a < 0 ? ' − ' : ' + ') : a < 0 ? '−' : ''}
        {mag}
        {k > 0 && <i>{s}</i>}
        {k > 0 && superscript(k)}
      </span>,
    )
  })
  return <>{parts.length ? parts : '0'}</>
}
const Frac = ({ a, b }: { a: ReactNode; b: ReactNode }) => (
  <span className="frac">
    <span>{a}</span>
    <span>{b}</span>
  </span>
)

export const paramValue = (b: Block, def: BlockType | undefined, name: string): Json => {
  const v = b.params?.[name] ?? def?.params.find((p) => p.name === name)?.default ?? ''
  return v !== null && typeof v === 'object' && !Array.isArray(v) && 'value' in v ? v.value : v
}
const short = (v: Json): string => {
  if (typeof v === 'number') return formatNumber(v, 4)
  if (Array.isArray(v))
    return v.length === 1 && !Array.isArray(v[0])
      ? short(v[0])
      : v.length <= 3 && !Array.isArray(v[0])
        ? '[' + v.map(short).join(' ') + ']'
        : matrixText(v).length < 10
          ? matrixText(v)
          : `[${v.length}]`
  return String(v)
}

export function BlockSymbol({ block, def }: { block: Block; def?: BlockType }) {
  if (!def) return <span className="sym-text">?</span>
  const s = def.symbol
  if (art[s]) return art[s]
  if (s.startsWith('value:'))
    return <span className="sym-text">{short(paramValue(block, def, s.slice(6)))}</span>
  if (s.startsWith('text:')) return <span className="sym-text">{s.slice(5)}</span>
  if (s.startsWith('frac:')) {
    const [a, b] = s.slice(5).split('|')
    return (
      <span className="sym-text">
        <Frac a={a} b={b} />
      </span>
    )
  }
  if (s === 'tf' || s === 'tfz') {
    const [n, d] = [paramValue(block, def, 'num'), paramValue(block, def, 'den')] as number[][]
    const v = s === 'tf' ? 's' : 'z'
    return Array.isArray(n) && Array.isArray(d) ? (
      <span className="sym-text small">
        <Frac a={<Poly v={n} s={v} />} b={<Poly v={d} s={v} />} />
      </span>
    ) : null
  }
  return def.shape === 'subsystem' ? (
    art_sub
  ) : def.shape === 'sum' || def.shape === 'bar' ? null : (
    <span className="sym-text small">{def.title}</span>
  )
}
const art_sub = line('M4 6h16v12H4zM7 10h3v4H7zM14 10h3v4h-3zM10 12h4')
