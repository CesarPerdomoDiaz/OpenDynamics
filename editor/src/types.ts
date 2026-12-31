export type Json = null | boolean | number | string | Json[] | { [k: string]: Json }
export interface End {
  block: string
  port: string
}
export interface Wire {
  from: End
  to: End
  [k: string]: unknown
}
export interface Block {
  type: string
  version: number
  name: string
  params?: Record<string, Json>
  graph?: Graph
  [k: string]: unknown
}
export interface Graph {
  blocks: Record<string, Block>
  wires: Record<string, Wire>
}
export interface Place {
  x: number
  y: number
  w?: number
  flip?: boolean
  shown?: string[]
}
export interface Doc extends Graph {
  format: string
  formatVersion: number
  id: string
  name: string
  description: string
  layout: Record<string, Place>
  experiment: Record<string, Json>
  [k: string]: unknown
}
export type Kind =
  | 'signal'
  | 'power'
  | 'electrical'
  | 'shaft'
  | 'ac'
  | 'grid'
  // pins of the electrical library: three phases in one, other things that flow, and an end that fits to all
  | 'phases'
  | 'rotation'
  | 'translation'
  | 'heat'
  | 'magnetic'
  | 'any'
export interface PortDef {
  name: string
  label: string
  kind: Kind
  width: number
  unit: string
  probe: boolean
  optional: boolean
  doc: string
}
export interface Terminals {
  inputs: PortDef[]
  outputs: PortDef[]
}
export interface ParamDef {
  name: string
  label: string
  kind: 'real' | 'int' | 'bool' | 'enum' | 'vector' | 'matrix' | 'string' | 'names' | 'profile' | 'json'
  default: Json
  unit: string
  min: number | null
  max: number | null
  options: string[]
  doc: string
  group: string
}
export interface BlockType extends Terminals {
  type: string
  version: number
  title: string
  category: string
  doc: string
  shape: string
  symbol: string
  role: string
  origin: string
  params: ParamDef[]
}
export interface Diagnostic {
  severity: 'error' | 'warning' | 'info'
  code: string
  message: string
  block: string
  port: string
  hint: string
  related: string[]
}
export interface Signal {
  name: string
  label: string
  path: string
  port: string
  unit: string
  probe: boolean
  discrete: boolean
  clock: number
}
export interface Flow {
  block: string
  name: string
  role: string
  energy: number
}
export interface Ledger {
  flows: Flow[]
  stores: { block: string; name: string; initial: number; final: number; change: number }[]
  input: number
  served: number
  export: number
  loss: number
  storedChange: number
  unserved: number
  curtailed: number
  mismatch: number
  throughput: number
  relativeResidual: number
}
export interface RunSummary {
  runId: string
  revision: number
  status: 'success' | 'cancelled' | 'failed' | 'infeasible'
  message: string
  samples: number
  signals: Signal[]
  events: { t: number; kind: string; block: string; message: string }[]
  eventCount: number
  ledger: Partial<Ledger>
  warnings: string[]
  meta: Record<string, any>
  /** other names of recorded signals: outputs of subsystems */ aliases?: Record<string, string>
}
export interface Run extends RunSummary {
  label: string
  slot: number
  pinned: boolean
  mathKey: string
  elapsed: number
  /** run of a changed copy, such as a worst case or a proposal */ variant?: boolean
}
export interface Trace {
  runId: string
  signals: string[]
  t: number[]
  v: number[][]
  full: boolean
}
export interface FileRef {
  path: string
  source: 'home' | 'example'
}
