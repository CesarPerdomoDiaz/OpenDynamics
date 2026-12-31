import { useEffect, useRef, useState } from 'react'
import { ReactFlowProvider, useViewport } from '@xyflow/react'
import { Canvas } from './Canvas'
import { Palette } from './Palette'
import { Inspector } from './Inspector'
import { Dock, download } from './Dock'
import { isDirty, useStore } from './store'
import { engine } from './api'
import { emptyDoc, firstSentence, formatNumber, graphAt } from './doc'
import { ReviewPanel } from './Review'
import { ModelTree, Ribbon } from './Ribbon'

function Menu({ label, items }: { label: string; items: ([string, () => void, string?] | null)[] }) {
  const [open, setOpen] = useState(false)
  const box = useRef<HTMLDivElement>(null)
  useEffect(() => {
    if (!open) return
    const f = (e: PointerEvent) => {
      if (!box.current?.contains(e.target as Node)) setOpen(false)
    }
    addEventListener('pointerdown', f, true)
    box.current?.querySelector<HTMLElement>('[role=menuitem]')?.focus()
    return () => removeEventListener('pointerdown', f, true)
  }, [open])
  const key = (e: React.KeyboardEvent) => {
    const all = [...(box.current?.querySelectorAll<HTMLElement>('[role=menuitem]') ?? [])],
      i = all.indexOf(document.activeElement as HTMLElement)
    if (e.key === 'Escape') {
      setOpen(false)
      box.current?.querySelector('button')?.focus()
    }
    if (e.key === 'ArrowDown') {
      e.preventDefault()
      all[(i + 1) % all.length]?.focus()
    }
    if (e.key === 'ArrowUp') {
      e.preventDefault()
      all[(i - 1 + all.length) % all.length]?.focus()
    }
  }
  return (
    <div className="menu" ref={box} onKeyDown={key}>
      <button aria-haspopup="menu" aria-expanded={open} onClick={() => setOpen(!open)}>
        {label}
      </button>
      {open && (
        <div className="menu-pop" role="menu">
          {items.map((it, i) =>
            it ? (
              <button
                key={i}
                role="menuitem"
                onClick={() => {
                  setOpen(false)
                  it[1]()
                }}
              >
                {it[0]}
                {it[2] && <kbd>{it[2]}</kbd>}
              </button>
            ) : (
              <hr key={i} />
            ),
          )}
        </div>
      )}
    </div>
  )
}

function useGuard() {
  return (f: () => void) => {
    if (!isDirty(useStore.getState()) || confirm('Discard the changes that are not saved to a file?')) f()
  }
}

function TopBar() {
  const s = useStore()
  const guard = useGuard()
  const file = useRef<HTMLInputElement>(null)
  return (
    <header className="topbar">
      <div className="brand">
        <img src="/icon.svg" alt="" width="24" height="24" />
        <span>
          OpenDynamics <b>Studio</b>
        </span>
      </div>
      <Menu
        label="File"
        items={[
          ['New', () => guard(() => s.load(emptyDoc(), null))],
          ['Open…', () => s.set({ dialog: 'open' })],
          ['Examples…', () => s.set({ dialog: 'examples' })],
          null,
          ['Save', () => s.save(), 'Ctrl S'],
          ['Save as…', () => s.set({ dialog: 'save', overwrite: false })],
          null,
          ['Import model file…', () => file.current?.click()],
          [
            'Download model',
            async () =>
              download(
                `${s.doc.id}.od.json`,
                await engine.call('text', { model: s.doc }),
                'application/json',
              ),
          ],
          [
            'Export Julia script',
            async () => {
              try {
                download(`${s.doc.id}.jl`, await engine.call('julia', { model: s.doc, file: s.file }))
              } catch (e) {
                s.toast((e as Error).message, 'error')
              }
            },
          ],
          ...(['circuit', 'jl'] as const).map(
            (kind) =>
              [
                kind === 'circuit' ? 'Export circuit as text' : 'Export circuit as Julia script',
                async () => {
                  try {
                    const block = s.selected[0] ? (s.path ? `${s.path}/` : '') + s.selected[0] : ''
                    const text = await engine.call('circuit', {
                      model: s.doc,
                      file: s.file,
                      block,
                      script: kind === 'jl',
                    })
                    download(`${s.doc.id}${kind === 'jl' ? '-circuit.jl' : '.circuit'}`, text)
                  } catch (e) {
                    s.toast((e as Error).message, 'error')
                  }
                },
              ] as [string, () => void],
          ),
          [
            'Export project bundle',
            async () => {
              try {
                const r = await engine.call('bundle', {
                  model: s.doc,
                  file: s.file,
                  path: s.doc.id,
                  runId: s.current ?? '',
                })
                s.toast(`Bundle written to ${r.path}`)
              } catch (e) {
                s.toast((e as Error).message, 'error')
              }
            },
          ],
        ]}
      />
      <Menu
        label="Edit"
        items={[
          ['Undo', s.undo, 'Ctrl Z'],
          ['Redo', s.redo, 'Ctrl Y'],
          null,
          ['Cut', s.cut, 'Ctrl X'],
          ['Copy', s.copy, 'Ctrl C'],
          ['Paste', s.paste, 'Ctrl V'],
          ['Duplicate', s.duplicate, 'Ctrl D'],
          ['Delete', s.removeSelected, 'Del'],
          null,
          ['Flip', s.flip, 'F'],
          ['Group into subsystem', s.group, 'Ctrl G'],
          ['Arrange the diagram', s.arrange],
        ]}
      />
      <Menu
        label="Agent"
        items={
          s.invited
            ? [
                ['How to connect', () => s.set({ dialog: 'agent' })],
                ['End the invitation', () => s.invite(false)],
              ]
            : [['Invite an agent', () => s.invite(true)]]
        }
      />
      <Menu
        label="Help"
        items={[
          ['Keyboard and mouse', () => s.set({ dialog: 'help' })],
          [
            s.theme === 'dark' ? 'Light theme' : 'Dark theme',
            () => s.set({ theme: s.theme === 'dark' ? 'light' : 'dark' }),
          ],
        ]}
      />
      <input
        ref={file}
        type="file"
        accept=".json"
        hidden
        onChange={async (e) => {
          const f = e.target.files?.[0]
          e.target.value = ''
          if (!f) return
          try {
            const r = await engine.call('parse', { text: await f.text() })
            guard(() => s.load(r.model, null))
          } catch (x) {
            s.toast((x as Error).message, 'error')
          }
        }}
      />
      {s.invited && (
        <span
          className="invited"
          data-testid="invited"
          title="An agent may read this diagram and propose changes. It cannot change anything itself."
        >
          Agent invited
        </span>
      )}
      <div className="doc-name" data-testid="doc-name">
        {s.doc.name}
        {isDirty(s) && <span title="Not saved to a file"> •</span>}
      </div>
      <div className="iconset">
        <button onClick={s.undo} disabled={!s.past.length} aria-label="Undo" title="Undo (Ctrl Z)">
          <svg viewBox="0 0 20 20">
            <path d="M7 4L3 8l4 4M3 8h9a5 5 0 010 9H8" />
          </svg>
        </button>
        <button onClick={s.redo} disabled={!s.future.length} aria-label="Redo" title="Redo (Ctrl Y)">
          <svg viewBox="0 0 20 20">
            <path d="M13 4l4 4-4 4M17 8H8a5 5 0 000 9h4" />
          </svg>
        </button>
      </div>
      <button
        className="theme"
        aria-label={s.theme === 'dark' ? 'Use the light theme' : 'Use the dark theme'}
        title={s.theme === 'dark' ? 'Light theme' : 'Dark theme'}
        onClick={() => s.set({ theme: s.theme === 'dark' ? 'light' : 'dark' })}
      >
        <svg viewBox="0 0 20 20">
          <path d="M10 3a7 7 0 100 14 7 7 0 000-14z" />
          <path d="M10 3a7 7 0 010 14z" className="solid" />
        </svg>
      </button>
    </header>
  )
}

function RunTools() {
  const s = useStore()
  return (
    <>
      {s.running ? (
        <button className="run stop" onClick={s.stop} data-testid="stop">
          <svg viewBox="0 0 16 16">
            <rect x="3" y="3" width="10" height="10" rx="1" />
          </svg>
          Stop
        </button>
      ) : (
        <button
          className="run"
          onClick={() => s.run()}
          disabled={s.engine !== 'ready' || !Object.keys(s.doc.blocks).length}
          data-testid="run"
          title="Run (Ctrl Enter)"
        >
          <svg viewBox="0 0 16 16">
            <path d="M4 2.500l9 5.500-9 5.500z" />
          </svg>
          Run
        </button>
      )}
      <div className="runset">
        <Horizon />
        <label className="live" title="Run again after every change, and show sliders for tuning">
          <input
            type="checkbox"
            data-testid="live"
            checked={s.live}
            onChange={(e) => s.set({ live: e.target.checked })}
          />
          Live
        </label>
      </div>
    </>
  )
}

const SLOW_START = 'Julia compiles the program after an update. This takes a few minutes, once.'
/** Has the engine been starting for longer than usual? */
function useSlowStart(starting: boolean) {
  const [slow, setSlow] = useState(false)
  useEffect(() => {
    setSlow(false)
    if (!starting) return
    const t = setTimeout(() => setSlow(true), 15_000)
    return () => clearTimeout(t)
  }, [starting])
  return slow
}

function StatusBar() {
  const s = useStore(),
    { zoom } = useViewport()
  const errors = s.diagnostics.filter((d) => d.severity === 'error').length
  const slow = useSlowStart(s.engine === 'starting' || s.engine === 'connecting')
  const status = s.running
    ? s.running.phase === 'compiling'
      ? 'Compiling…'
      : s.running.phase !== 'running'
        ? `${s.running.phase[0].toUpperCase()}${s.running.phase.slice(1)}…`
        : `Simulating ${Math.round(s.running.fraction * 100)} %`
    : {
        connecting: slow ? SLOW_START : 'Connecting…',
        starting: slow ? SLOW_START : 'Engine starting…',
        lost: 'Engine not reachable',
        denied: 'Open the address printed by the launcher',
        ready: '',
      }[s.engine] ||
      (errors
        ? `${errors} problem${errors > 1 ? 's' : ''}`
        : (() => {
            const r = s.runs.find((q) => q.runId === s.current)
            return r
              ? r.status === 'success'
                ? `Finished in ${r.elapsed < 1000 ? `${formatNumber(r.elapsed, 3)} ms` : `${formatNumber(r.elapsed / 1000, 3)} s`}`
                : r.status === 'infeasible'
                  ? 'Stopped: infeasible'
                  : r.status === 'cancelled'
                    ? 'Cancelled'
                    : 'Failed'
              : 'Ready'
          })())
  const ex = s.doc.experiment as Record<string, any>
  return (
    <footer className="statusbar">
      <span
        className={`status ${s.engine !== 'ready' ? 'wait' : errors ? 'bad' : ''}`}
        role="status"
        data-testid="status"
      >
        {status}
      </span>
      {s.running && (
        <div className="progress">
          <i style={{ width: `${Math.max(3, s.running.fraction * 100)}%` }} />
        </div>
      )}
      <span className="spacer" />
      <span>{Object.keys(graphAt(s.doc, s.path).blocks).length} blocks</span>
      <span title="Zoom">{Math.round(zoom * 100)} %</span>
      <span title="Solver">{ex.mode === 'dispatch' ? 'dispatch' : String(ex.solver ?? '')}</span>
    </footer>
  )
}
function Horizon() {
  const stop = useStore((s) => s.doc.experiment.tStop)
  const [v, setV] = useState(String(stop))
  useEffect(() => setV(String(stop)), [stop])
  const commit = () => {
    const n = Number(v),
      s = useStore.getState()
    if (Number.isFinite(n) && n > Number(s.doc.experiment.tStart ?? 0)) {
      if (n !== stop) s.commit({ ...s.doc, experiment: { ...s.doc.experiment, tStop: n } })
    } else setV(String(stop))
  }
  return (
    <label className="horizon">
      Stop at
      <input
        data-testid="horizon"
        value={v}
        onChange={(e) => setV(e.target.value)}
        onBlur={commit}
        onKeyDown={(e) => e.key === 'Enter' && commit()}
      />
      s
    </label>
  )
}

function Copy({ text }: { text: string }) {
  const [done, setDone] = useState(false)
  return (
    <div className="copy">
      <pre>{text}</pre>
      <button
        onClick={async () => {
          await navigator.clipboard.writeText(text)
          setDone(true)
          setTimeout(() => setDone(false), 1500)
        }}
      >
        {done ? 'Copied' : 'Copy'}
      </button>
    </div>
  )
}
function Crumbs() {
  const path = useStore((s) => s.path),
    doc = useStore((s) => s.doc)
  const ids = path ? path.split('/') : []
  return (
    <nav className="crumbs" aria-label="Diagram level">
      <button aria-current={!path} onClick={() => useStore.getState().enter('')}>
        {doc.name}
      </button>
      {ids.map((id, i) => {
        const p = ids.slice(0, i).join('/')
        return (
          <span key={i}>
            {' '}
            ▸{' '}
            <button
              aria-current={i === ids.length - 1}
              onClick={() => useStore.getState().enter(ids.slice(0, i + 1).join('/'))}
            >
              {graphAt(doc, p).blocks[id]?.name ?? id}
            </button>
          </span>
        )
      })}
    </nav>
  )
}

const folderNames: Record<string, string> = {
  control: 'Control and simple circuits',
  electrical: 'Electrical library',
  machines: 'Machines and three-phase networks',
  vehicle: 'Vehicles',
  microgrid: 'Microgrids',
  labs: 'Labs',
}
const folderOf = (path: string) => (path.includes('/') ? path.slice(0, path.indexOf('/')) : '')
const rankOf = (folder: string) => Object.keys(folderNames).indexOf(folder)

function Dialogs() {
  const s = useStore()
  const ref = useRef<HTMLDialogElement>(null)
  const guard = useGuard()
  const [files, setFiles] = useState<any>(null),
    [name, setName] = useState('')
  useEffect(() => {
    if (!s.dialog) return
    if (!ref.current?.open) ref.current?.showModal()
    if (s.dialog === 'save')
      setName(s.file?.source === 'home' ? s.file.path.replace(/\.od\.json$/, '') : s.doc.name)
  }, [s.dialog])
  // asked again when the engine comes back, so that a list opened during a restart does not stay empty
  useEffect(() => {
    if (s.engine === 'ready' && (s.dialog === 'open' || s.dialog === 'examples'))
      engine
        .call('files')
        .then(setFiles)
        .catch(() => {
          /* the engine went away; it asks again when ready */
        })
  }, [s.dialog, s.engine])
  if (!s.dialog) return null
  const close = () => s.set({ dialog: null, overwrite: false })
  const examples = s.dialog === 'examples'
  const list: { path: string; name: string; description: string }[] | undefined = examples
    ? files?.examples
    : files?.models
  const folders = [...new Set(list?.map((f) => folderOf(f.path)))].sort((a, b) => rankOf(a) - rankOf(b))
  return (
    <dialog
      ref={ref}
      onClose={close}
      onClick={(e) => {
        if (e.target === ref.current) close()
      }}
    >
      {(s.dialog === 'open' || s.dialog === 'examples') && (
        <>
          <h2>{s.dialog === 'open' ? 'Open a model' : 'Examples and labs'}</h2>
          {s.dialog === 'open' && <p className="quiet">{files?.home}</p>}
          <div className="files">
            {folders.map((folder) => (
              <section key={folder}>
                {folder && <h3>{(examples && folderNames[folder]) || folder}</h3>}
                <ul>
                  {list!
                    .filter((f) => folderOf(f.path) === folder)
                    .map((f) => (
                      <li key={f.path}>
                        <button
                          data-testid={`file-${f.path}`}
                          title={`${f.path}\n${f.description}`}
                          onClick={() =>
                            guard(() => s.open({ path: f.path, source: examples ? 'example' : 'home' }))
                          }
                        >
                          <strong>{f.name}</strong>
                          <span>{examples ? firstSentence(f.description) : f.path}</span>
                        </button>
                      </li>
                    ))}
                </ul>
              </section>
            ))}
            {list && !list.length && <p className="quiet">No models saved here yet.</p>}
            {!list && <p className="quiet">Reading files…</p>}
          </div>
        </>
      )}
      {s.dialog === 'save' && (
        <form
          method="dialog"
          onSubmit={(e) => {
            e.preventDefault()
            if (name.trim()) s.save(name.trim(), s.overwrite)
          }}
        >
          <h2>Save model</h2>
          <label className="field wide">
            File name
            <input
              autoFocus
              data-testid="save-name"
              value={name}
              onChange={(e) => {
                setName(e.target.value)
                s.set({ overwrite: false })
              }}
            />
          </label>
          <p className="quiet">Saved in {s.hello?.home}</p>
          {s.overwrite && (
            <p className="diag warning">
              A file with this name exists. Save again to replace it; the old version is kept as a .bak file.
            </p>
          )}
          <div className="row end">
            <button type="button" onClick={close}>
              Cancel
            </button>
            <button className="primary" data-testid="save-ok">
              {s.overwrite ? 'Replace' : 'Save'}
            </button>
          </div>
        </form>
      )}
      {s.dialog === 'agent' && (
        <>
          <h2>Work with an agent</h2>
          <p>
            While the invitation lasts, an agent on this computer can read the diagram you have open and
            propose changes to it. You see every proposal with your checks before and after, and only you can
            accept it.
          </p>
          <p>
            Add this to the settings of your agent once. It is a standard MCP server and works with any client
            that supports it:
          </p>
          <Copy
            text={JSON.stringify(
              {
                mcpServers: {
                  opendynamics: {
                    command: s.hello?.launcher ?? 'opendynamics',
                    args: ['mcp', '--workspace', s.hello?.home ?? '.'],
                  },
                },
              },
              null,
              2,
            )}
          />
          <p>Or, for Claude Code, run:</p>
          <Copy
            text={`claude mcp add opendynamics -- "${s.hello?.launcher ?? 'opendynamics'}" mcp --workspace "${s.hello?.home ?? '.'}"`}
          />
          <p>
            Then ask it, for example:{' '}
            <i>Read the model “studio” and reduce the peak current without breaking my checks.</i>
          </p>
          <p className="quiet">
            The agent can also edit model files in {s.hello?.home}. The agent program itself may send what it
            reads to its own provider.
          </p>
        </>
      )}
      {s.dialog === 'help' && (
        <>
          <h2>Keyboard and mouse</h2>
          <table className="mini-table keys">
            <tbody>
              {[
                ['Add a block', 'Double-click the diagram, or press / and type'],
                ['Connect', 'Drag from one terminal to another, or use Connections in the inspector'],
                ['Branch a wire', 'Drag from an input and drop on the wire'],
                ['Run', 'Ctrl Enter'],
                ['Move a block', 'Drag, or arrow keys (Shift for larger steps)'],
                ['Pan and zoom', 'Scroll, Ctrl scroll, or drag with the right button'],
                ['Select several', 'Drag on the background, or Shift-click'],
                ['Undo, redo', 'Ctrl Z, Ctrl Y'],
                ['Cut, copy, paste, duplicate', 'Ctrl X, C, V, D'],
                ['Flip a block', 'F'],
                ['Group into a subsystem', 'Ctrl G; double-click to open it, Escape to leave'],
                ['Save', 'Ctrl S'],
                ['Walk through blocks', 'Tab, Enter to select'],
              ].map(([a, b]) => (
                <tr key={a}>
                  <th scope="row">{a}</th>
                  <td>{b}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </>
      )}
      {s.dialog !== 'save' && (
        <div className="row end">
          <button onClick={close}>Close</button>
        </div>
      )}
    </dialog>
  )
}

function useShortcuts() {
  useEffect(() => {
    const f = (e: KeyboardEvent) => {
      const s = useStore.getState(),
        t = e.target as HTMLElement,
        typing = t.matches?.('input:not([type=checkbox]):not([type=range]),textarea,select'),
        mod = e.ctrlKey || e.metaKey,
        k = e.key.toLowerCase()
      if (s.dialog || (s.preview && k !== 'escape')) return
      const go = (fn: () => void) => {
        e.preventDefault()
        fn()
      }
      if (mod && k === 'enter')
        return go(() => {
          ;(document.activeElement as HTMLElement)?.blur()
          s.run()
        })
      if (mod && k === 's')
        return go(() => {
          ;(document.activeElement as HTMLElement)?.blur()
          useStore.getState().save()
        })
      if (typing) return
      if (mod && k === 'z') return go(e.shiftKey ? s.redo : s.undo)
      if (mod && k === 'y') return go(s.redo)
      if (mod && k === 'c' && !getSelection()?.toString()) return go(s.copy)
      if (mod && k === 'x') return go(s.cut)
      if (mod && k === 'v') return go(s.paste)
      if (mod && k === 'd') return go(s.duplicate)
      if (mod && k === 'g') return go(s.group)
      if (mod && k === 'a') return go(() => s.select(Object.keys(graphAt(s.doc, s.path).blocks)))
      if (mod || e.altKey) return
      if (k === 'delete' || k === 'backspace') return go(s.removeSelected)
      if (k === '/') return go(() => document.getElementById('palette-search')?.focus())
      if (k === 'f' && s.selected.length) return go(s.flip)
      if (k === 'escape' && s.preview) return s.look(null)
      if (k === 'escape')
        return s.selected.length || s.selectedWires.length
          ? s.select([])
          : s.path
            ? s.enter(s.path.includes('/') ? s.path.slice(0, s.path.lastIndexOf('/')) : '')
            : undefined
      const step = e.shiftKey ? 50 : 10,
        d = { arrowleft: [-step, 0], arrowright: [step, 0], arrowup: [0, -step], arrowdown: [0, step] }[k]
      if (d && s.selected.length && !t.closest('[role=tablist],[role=menu]')) {
        e.preventDefault()
        e.stopPropagation()
        s.nudge(d[0], d[1])
      }
    }
    addEventListener('keydown', f, true)
    const leave = (e: BeforeUnloadEvent) => {
      if (isDirty(useStore.getState()) && !localStorage.getItem('od-recovery')) e.preventDefault()
    }
    addEventListener('beforeunload', leave)
    return () => {
      removeEventListener('keydown', f, true)
      removeEventListener('beforeunload', leave)
    }
  }, [])
}

export function App() {
  useShortcuts()
  const guard = useGuard()
  const preview = useStore((s) => s.preview),
    proposals = useStore((s) => s.proposals),
    shown = proposals.find((p) => p.id === preview?.id),
    open = proposals.filter((p) => p.status === 'open')
  const theme = useStore((s) => s.theme),
    toasts = useStore((s) => s.toasts),
    recovered = useStore((s) => s.recovered),
    state = useStore((s) => s.engine)
  useEffect(() => {
    document.documentElement.dataset.theme = theme
    localStorage.setItem('od-theme', theme)
  }, [theme])
  return (
    <ReactFlowProvider>
      <div className={`app ${theme}`}>
        <TopBar />
        <Ribbon guard={guard} blank={() => useStore.getState().load(emptyDoc(), null)} run={<RunTools />} />
        <div className="side">
          <ModelTree />
          <Palette />
        </div>
        <main className="work">
          <Crumbs />
          {recovered && (
            <div className="notice" role="status">
              Your unsaved diagram from last time was restored.
              <button className="link" onClick={() => useStore.getState().load(emptyDoc(), null)}>
                Start empty
              </button>
              <button className="link" onClick={() => useStore.getState().set({ recovered: false })}>
                Keep
              </button>
            </div>
          )}
          {(state === 'lost' || state === 'denied') && (
            <div className="notice bad" role="alert">
              {state === 'lost'
                ? 'The engine is not reachable. Your diagram is safe here; reconnecting…'
                : 'This page was opened without its access key. Use the address printed by the launcher.'}
            </div>
          )}
          {!shown && open.length > 0 && (
            <div className="notice offer" role="status" data-testid="offer">
              <b>{open[0].author} proposes a change.</b> <span className="clip">{open[0].intent}</span>
              <button onClick={() => useStore.getState().look(open[0])} data-testid="review-open">
                Review
              </button>
            </div>
          )}
          {shown && (
            <div className="notice" role="status">
              {preview!.side === 'proposed'
                ? 'This is the proposal. Your diagram has not changed.'
                : 'This is your diagram.'}
            </div>
          )}
          <Canvas />
        </main>
        {shown ? <ReviewPanel p={shown} /> : <Inspector />}
        <Dock />
        <StatusBar />
        <Dialogs />
        <div className="toasts" aria-live="polite">
          {toasts.map((t) => (
            <div key={t.id} className={`toast ${t.tone}`}>
              {t.text}
            </div>
          ))}
        </div>
      </div>
    </ReactFlowProvider>
  )
}
