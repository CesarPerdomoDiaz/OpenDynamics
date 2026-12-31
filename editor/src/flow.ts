/** The load flow of a drawn grid, as the engine reports it, in words for the canvas. */
interface Power {
  P: number
  Q: number
}
export interface LoadFlow {
  buses: Record<string, { v: number; angle: number }>
  branches: Record<string, { a: Power; b: Power }>
  generators: Record<string, Power & { held: boolean }>
  balances: string[]
}

const power = (p: Power, sign = 1) => `${(sign * p.P).toFixed(1)} MW, ${tidy(sign * p.Q)} Mvar`
const tidy = (v: number) =>
  v
    .toFixed(1)
    .replace(/^-0\.0$/, '0.0')
    .replace('-', '−')

/** What stands under a block, or nothing. The arrow at a line shows where its active power goes on the screen. */
export function flowOf(f: LoadFlow | null, path: string, flip: boolean): string | undefined {
  if (!f) return
  const bus = f.buses[path],
    branch = f.branches[path],
    from = f.generators[path]
  if (bus) return `${bus.v.toFixed(4)} pu, ${tidy(bus.angle)}°`
  if (branch) {
    // counted where the power goes in
    const forward = branch.a.P >= branch.b.P,
      text = power(forward ? branch.a : branch.b)
    return forward !== flip ? `${text} →` : `← ${text}`
  }
  if (from)
    return [
      `${tidy(from.P)} MW, ${tidy(from.Q)} Mvar`,
      f.balances.includes(path) && 'balances',
      !from.held && 'at its limit',
    ]
      .filter(Boolean)
      .join(', ')
}
