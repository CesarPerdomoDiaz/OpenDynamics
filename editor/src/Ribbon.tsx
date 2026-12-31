// The toolbar under the menus: the common actions, in the order in which a model is made, run and studied.
import { useState, type ReactNode } from 'react'
import { useStore, type Tab } from './store'
import { graphAt, join } from './doc'
import type { Doc } from './types'

const icon = (d: string, extra?: ReactNode) => (
  <svg viewBox="0 0 24 24" aria-hidden="true">
    <path d={d} />
    {extra}
  </svg>
)
const icons = {
  new: icon('M6 3h8l4 4v14H6zM14 3v4h4M12 11v6M9 14h6'),
  open: icon('M3 19V5h6l2 3h9v3M3 19l3-8h16l-3 8z'),
  save: icon('M4 4h13l3 3v13H4zM8 4v5h8V4M7 20v-7h10v7'),
  examples: icon('M4 5h7v14H4zM13 5h7v14h-7M7 9h1M7 12h1M16 9h1M16 12h1'),
  arrange: icon('M3 5h6v5H3zM15 4h6v5h-6zM15 15h6v5h-6zM9 7.500h6M12 7.500v10h3'),
  group: icon('M3 3h18v18H3zM6.500 8h5v4h-5zM13 13h5v4h-5zM11.500 10h4v3'),
  flip: icon('M12 3v18M9 7L3 17h6zM15 7l6 10h-6z'),
  scopes: icon('M3 4h18v16H3zM5.500 14c2-7 4.500-7 6.500-2s4 3 6.500-3'),
  signals: icon('M3 6h4M3 12h4M3 18h4M10 6h11M10 12h7M10 18h9'),
  energy: icon('M13 2L5 14h6l-1 8 8-12h-6z'),
  checks: icon('M12 3l8 3v6c0 5-4 8-8 9-4-1-8-4-8-9V6zM8.500 12l2.500 2.500 4.500-5'),
  explore: icon('M4 20V4M4 20h16M8 16l3-5 3 3 5-8', <circle cx="19" cy="6" r="1.500" />),
  analysis: icon('M3 6h9c4 0 5 8 9 8M3 20h18M3 10h7c5 0 5 7 11 7'),
  flow: icon('M4 4v16M20 4v16M4 8h12M13 5l3 3-3 3M20 16H8M11 13l-3 3 3 3'),
  agent: icon('M12 3v3M6 6h12v10H6zM9 20h6M9.500 10v2M14.500 10v2M3 10v3M21 10v3'),
}

function Tool({
  name,
  label,
  hint,
  on,
  disabled,
  go,
}: {
  name: keyof typeof icons
  label: string
  hint: string
  on?: boolean
  disabled?: boolean
  go: () => void
}) {
  return (
    <button
      className="tool"
      aria-label={hint}
      title={hint}
      aria-pressed={on}
      disabled={disabled}
      onClick={go}
    >
      {icons[name]}
      <span>{label}</span>
    </button>
  )
}
const Section = ({ name, children }: { name: string; children: ReactNode }) => (
  <div className="tools" role="group" aria-label={name}>
    <div>{children}</div>
    <small>{name}</small>
  </div>
)

/** Are there blocks of a grid with phasors, at any level? */
const hasGrid = (blocks: Doc['blocks']): boolean =>
  Object.values(blocks).some((b) => b.type.startsWith('grid.') || (b.graph && hasGrid(b.graph.blocks)))

export function Ribbon({
  guard,
  blank,
  run,
}: {
  guard: (f: () => void) => void
  blank: () => void
  run: ReactNode
}) {
  const tab = useStore((s) => s.tab),
    dock = useStore((s) => s.dock),
    picked = useStore((s) => s.selected.length),
    shown = useStore((s) => s.showFlow),
    grid = useStore((s) => hasGrid(s.doc.blocks))
  const s = useStore.getState
  const panel = (t: Tab, name: keyof typeof icons, label: string, hint: string) => (
    <Tool
      name={name}
      label={label}
      hint={hint}
      on={dock && tab === t}
      go={() => s().set(dock && tab === t ? { dock: false } : { tab: t, dock: true })}
    />
  )
  return (
    <div className="ribbon">
      <Section name="File">
        <Tool name="new" label="New" hint="New empty model" go={() => guard(blank)} />
        <Tool name="open" label="Open" hint="Open a saved model" go={() => s().set({ dialog: 'open' })} />
        <Tool name="save" label="Save" hint="Save this model (Ctrl S)" go={() => s().save()} />
        <Tool
          name="examples"
          label="Examples"
          hint="Browse examples and labs"
          go={() => s().set({ dialog: 'examples' })}
        />
      </Section>
      <Section name="Diagram">
        <Tool name="arrange" label="Arrange" hint="Lay out the diagram" go={() => s().arrange()} />
        <Tool
          name="group"
          label="Subsystem"
          hint="Group the selected blocks (Ctrl G)"
          disabled={!picked}
          go={() => s().group()}
        />
        <Tool
          name="flip"
          label="Flip"
          hint="Flip the selected blocks (F)"
          disabled={!picked}
          go={() => s().flip()}
        />
      </Section>
      <Section name="Simulate">
        {run}
        {grid && (
          <Tool
            name="flow"
            label="Load flow"
            hint="Show the voltages of the buses and the powers of the lines at the start"
            on={shown}
            go={() => {
              // without a solution, the reason is under Problems
              s().set({ showFlow: !shown, ...(!shown && !s().loadFlow && { tab: 'problems', dock: true }) })
            }}
          />
        )}
      </Section>
      <Section name="Results">
        {panel('scopes', 'scopes', 'Scopes', 'Show the scopes')}
        {panel('signals', 'signals', 'Signals', 'Pick signals to plot')}
        {panel('energy', 'energy', 'Energy', 'Show where the energy went')}
      </Section>
      <Section name="Design">
        {panel('checks', 'checks', 'Checks', 'State what the model must do')}
        {panel('explore', 'explore', 'Explore', 'Sweep, search limits, tune and fit')}
        {panel('analysis', 'analysis', 'Linear', 'Bode plots, poles and state feedback')}
      </Section>
    </div>
  )
}

function Branch({ doc, path, depth }: { doc: Doc; path: string; depth: number }) {
  const here = useStore((s) => s.path)
  return (
    <>
      {Object.entries(graphAt(doc, path).blocks)
        .filter(([, b]) => b.graph)
        .map(([id, b]) => {
          const p = join(path, id)
          return (
            <li key={id}>
              <button
                style={{ paddingLeft: 10 + 14 * depth }}
                aria-current={here === p}
                onClick={() => useStore.getState().enter(p)}
              >
                <svg viewBox="0 0 16 16" aria-hidden="true">
                  <path d="M2 3h12v10H2zM5 6h3v3H5zM8 7.500h3v3" />
                </svg>
                {b.name}
              </button>
              <ul>
                <Branch doc={doc} path={p} depth={depth + 1} />
              </ul>
            </li>
          )
        })}
    </>
  )
}
/** The levels of the model. Hidden while there is only one. */
export function ModelTree() {
  const doc = useStore((s) => s.preview?.doc ?? s.doc),
    here = useStore((s) => s.path),
    [open, setOpen] = useState(true)
  if (!Object.values(doc.blocks).some((b) => b.graph)) return null
  return (
    <section className="tree" aria-label="Model levels">
      <button className="group" aria-expanded={open} onClick={() => setOpen(!open)}>
        <span className="chev" />
        Model
      </button>
      {open && (
        <ul>
          <li>
            <button
              style={{ paddingLeft: 10 }}
              aria-current={!here}
              onClick={() => useStore.getState().enter('')}
            >
              <svg viewBox="0 0 16 16" aria-hidden="true">
                <path d="M2 2h12v12H2zM4.500 5h3v2h-3zM9 9h3v2H9zM7.500 6H10v3" />
              </svg>
              {doc.name}
            </button>
          </li>
          <Branch doc={doc} path="" depth={1} />
        </ul>
      )}
    </section>
  )
}
