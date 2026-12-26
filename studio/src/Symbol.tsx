// Drawings inside blocks. All original line art on a 24-unit field, stroked with the current ink.
import type { ReactNode } from 'react'
import type { Block, BlockType, Json } from './types'
import { formatNumber, matrixText } from './doc'

const line = (d: string, extra?: ReactNode) => (
  <svg viewBox="0 0 24 24" className="sym" aria-hidden="true"><path d={d} />{extra}</svg>
)
const axes = <path d="M4 3v17h17" className="faint" />
const art: Record<string, ReactNode> = {
  step: line('M4 17h8V7h9', axes), ramp: line('M4 18h5l11-12', axes), sine: line('M3 12c3-10 6-10 9 0s6 10 9 0'), pulse: line('M3 17V8h5v9h5V8h5v9h3'),
  profile: line('M4 15h4V9h4v8h4V6h4', axes), noise: line('M3 12l2-5 2 9 2-7 2 5 2-9 2 11 2-6 2 3 2-3'),
  saturation: line('M4 18h4l8-12h4', <path d="M12 3v18M3 12h18" className="faint" />), deadzone: line('M4 19l4-7h8l4-7', <path d="M12 3v18M3 12h18" className="faint" />),
  relay: line('M4 17h11V7h5M9 17V7h6', <path d="M3 12h18" className="faint" />), zoh: line('M4 18v-4h4v-4h4V7h4v3h4', axes),
  switch: line('M2 7h6M2 17h6M16 12h6M8 7l8 5', <path d="M12 3v4" className="faint" />), lookup: line('M4 18l5-3 4-8 7-2', axes), ratelimit: line('M4 18h3L15 6h5', <path d="M7 18V6h8" className="faint" />), delay: line('M4 17V8h4v9M14 17V8h4v9M10 5h4M12.500 3.500L14 5l-1.500 1.500'), cartpole: line('M4 15h12v4H4zM10 15l5-11M2 21.500h20', <circle cx="15" cy="4" r="2" className="solid" />),
  scope: line('M4 5h16v14H4zM6 14c2-7 4-7 6-2s4 3 6-3'), motor: line('M12 4a8 8 0 100 16 8 8 0 000-16M8 15V9l4 4 4-4v6'), pendulum: line('M12 20L17 6M7 20h10', <circle cx="17" cy="6" r="2.500" className="solid" />),
  resistor: line('M1 12h4l1.500-4 3 8 3-8 3 8 3-8 1.500 4h4'), capacitor: line('M1 12h9M10 5v14M14 5v14M14 12h9'), inductor: line('M1 12h3c0-5 5-5 5 0 0-5 5-5 5 0 0-5 5-5 5 0h4'),
  vsource: line('M1 12h4M19 12h4M12 5a7 7 0 100 14 7 7 0 000-14M7.500 12h3M9 10.500v3M14 12h3'), isource: line('M1 12h4M19 12h4M12 5a7 7 0 100 14 7 7 0 000-14M16 12H8l3-2.500M8 12l3 2.500'),
  voltmeter: line('M1 12h4M19 12h4M12 5a7 7 0 100 14 7 7 0 000-14M9 9l3 6 3-6'), ammeter: line('M1 12h4M19 12h4M12 5a7 7 0 100 14 7 7 0 000-14M9 15l3-6 3 6M10 13h4'),
  ground: line('M12 2v7M4 9h16M7.500 13.500h9M10.500 18h3'), battery: line('M4 7h15v10H4zM19 10h2v4h-2M8 10v4M6 12h4M13 12h3'), supercap: line('M4 12h5M9 5v14M13 5c3 4 3 10 0 14M14.500 12H20'),
  load: line('M12 3v10M8 9l4 4 4-4M5 20h14M5 16h14'), generator: line('M12 4a8 8 0 100 16 8 8 0 000-16M8 12c1.500-4 2.700-4 4 0s2.500 4 4 0'), solar: line('M4 19l3-11h10l3 11zM10 8l-1 11M14 8l1 11M5.500 13.500h13M12 5V2M6 5L4.500 3.500M18 5l1.500-1.500'),
  grid: line('M12 3L7 21M12 3l5 18M6 8h12M5 12h14M9 14l6 5M15 14l-6 5'), converter: line('M4 5h16v14H4zM4 19L20 5M7 9h4M15 14c.7-1.500 1.300-1.500 2 0s1.300 1.500 2 0'), store: line('M5 7c0-4 14-4 14 0v10c0 4-14 4-14 0zM5 7c0 4 14 4 14 0M5 12c0 4 14 4 14 0'),
  drive: line('M3 6h8v12H3zM3 18l8-12M11 12h3M18 8a4 4 0 100 8 4 4 0 000-8'), ems: line('M12 3v5M12 8l-7 5M12 8l7 5M12 8v5M3 13h5v5H3zM9.500 13h5v5h-5zM16 13h5v5h-5z'),
}

const superscript = (n: number) => (n === 1 ? '' : <sup>{n}</sup>)
function Poly({ v, s }: { v: number[]; s: string }) {
  const c = v.slice(v.findIndex((x) => x !== 0))
  const parts: ReactNode[] = []
  c.forEach((a, i) => {
    if (a === 0) return
    const k = c.length - 1 - i, mag = Math.abs(a) === 1 && k ? '' : formatNumber(Math.abs(a), 3)
    parts.push(<span key={i}>{parts.length ? (a < 0 ? ' − ' : ' + ') : a < 0 ? '−' : ''}{mag}{k > 0 && <i>{s}</i>}{k > 0 && superscript(k)}</span>)
  })
  return <>{parts.length ? parts : '0'}</>
}
const Frac = ({ a, b }: { a: ReactNode; b: ReactNode }) => <span className="frac"><span>{a}</span><span>{b}</span></span>

export const paramValue = (b: Block, def: BlockType | undefined, name: string): Json => {
  const v = b.params?.[name] ?? def?.params.find((p) => p.name === name)?.default ?? ''
  return v !== null && typeof v === 'object' && !Array.isArray(v) && 'value' in v ? v.value : v
}
const short = (v: Json): string => {
  if (typeof v === 'number') return formatNumber(v, 4)
  if (Array.isArray(v)) return v.length === 1 && !Array.isArray(v[0]) ? short(v[0]) : v.length <= 3 && !Array.isArray(v[0]) ? '[' + v.map(short).join(' ') + ']' : matrixText(v).length < 10 ? matrixText(v) : `[${v.length}]`
  return String(v)
}

export function BlockSymbol({ block, def }: { block: Block; def?: BlockType }) {
  if (!def) return <span className="sym-text">?</span>
  const s = def.symbol
  if (art[s]) return art[s]
  if (s.startsWith('value:')) return <span className="sym-text">{short(paramValue(block, def, s.slice(6)))}</span>
  if (s.startsWith('text:')) return <span className="sym-text">{s.slice(5)}</span>
  if (s.startsWith('frac:')) { const [a, b] = s.slice(5).split('|'); return <span className="sym-text"><Frac a={a} b={b} /></span> }
  if (s === 'tf' || s === 'tfz') {
    const [n, d] = [paramValue(block, def, 'num'), paramValue(block, def, 'den')] as number[][]
    const v = s === 'tf' ? 's' : 'z'
    return Array.isArray(n) && Array.isArray(d) ? <span className="sym-text small"><Frac a={<Poly v={n} s={v} />} b={<Poly v={d} s={v} />} /></span> : null
  }
  return def.shape === 'subsystem' ? art_sub : def.shape === 'sum' || def.shape === 'bar' ? null : <span className="sym-text small">{def.title}</span>
}
const art_sub = line('M4 6h16v12H4zM7 10h3v4H7zM14 10h3v4h-3zM10 12h4')
