import { create } from 'zustand'
import { engine, EngineError } from './api'
import * as D from './doc'
import type { LoadFlow } from './flow'
import type { BlockType, Diagnostic, Doc, End, FileRef, Json, Run, RunSummary, Terminals } from './types'
import {
  applySet,
  checkKey,
  experimentOf,
  signalsIn,
  type Proposal,
  type Verdict,
  type Verification,
} from './demands'

export type Mark = 'added' | 'removed' | 'changed'
export type Tab =
  'scopes' | 'signals' | 'checks' | 'explore' | 'problems' | 'equations' | 'analysis' | 'energy' | 'runs'
export interface Toast {
  id: number
  text: string
  tone: 'info' | 'error'
}
export type Dialog = null | 'open' | 'save' | 'examples' | 'help' | 'design' | 'agent'

interface State {
  engine: typeof engine.state
  hello: any
  catalog: BlockType[]
  types: Record<string, BlockType>
  doc: Doc
  past: Doc[]
  future: Doc[]
  revision: number
  savedDoc: Doc | null
  file: FileRef | null
  path: string
  selected: string[]
  selectedWires: string[]
  terminals: Record<string, Terminals>
  equations: Record<string, string[]>
  /** the load flow of a drawn grid, found again after each change */
  loadFlow: LoadFlow | null
  showFlow: boolean
  diagnostics: Diagnostic[]
  checkedRevision: number
  runs: Run[]
  current: string | null
  running: { id: string; phase: string; fraction: number; started: number } | null
  live: boolean
  tab: Tab
  dock: boolean
  dialog: Dialog
  toasts: Toast[]
  theme: 'light' | 'dark'
  picked: string[]
  cursor: { a: number | null; b: number | null }
  focusRequest: { path: string; n: number } | null
  recovered: boolean
  overwrite: boolean
  verification: { key: string; result: Verification } | null
  job: { id: string; label: string; fraction: number } | null
  plotRange: { a: number; b: number; n: number } | null
  invited: boolean
  proposals: Proposal[]
  /** A proposal on show: the diagram drawn is `doc`, not the one being edited, and it cannot be changed. */
  preview: {
    id: string
    side: 'now' | 'proposed'
    doc: Doc
    terminals: Record<string, Terminals>
    marks: Record<string, Mark>
    wires: Record<string, Mark>
  } | null
}
interface Actions {
  commit: (d: Doc) => void
  undo: () => void
  redo: () => void
  load: (d: Doc, file: FileRef | null) => void
  select: (blocks: string[], wires?: string[]) => void
  enter: (path: string) => void
  /** Put a Ground below a block and join it to its negative pin. */
  addGround: (block: string) => void
  add: (type: string, x: number, y: number, params?: Record<string, Json>, wire?: End) => string | null
  connect: (a: End, b: End) => void
  removeSelected: () => void
  copy: () => void
  cut: () => void
  paste: () => void
  duplicate: () => void
  group: () => void
  flip: () => void
  nudge: (dx: number, dy: number) => void
  setParam: (path: string, name: string, v: Json) => void
  run: () => Promise<void>
  stop: () => void
  pin: (id: string, on: boolean) => void
  renameRun: (id: string, label: string) => void
  toast: (text: string, tone?: Toast['tone']) => void
  locate: (path: string) => void
  save: (as?: string, overwrite?: boolean) => Promise<boolean>
  open: (f: FileRef) => Promise<void>
  set: (p: Partial<State>) => void
  work: <T>(label: string, method: string, params: Record<string, unknown>) => Promise<T | null>
  verify: () => Promise<void>
  runVariant: (doc: Doc, label: string) => Promise<Run | null>
  showCase: (v: Verdict & { set?: Record<string, Json> }) => Promise<void>
  arrange: () => Promise<void>
  invite: (on: boolean) => Promise<void>
  look: (p: Proposal | null, side?: 'now' | 'proposed') => Promise<void>
  decide: (
    id: string,
    decision: 'accepted' | 'rejected',
    keys: string[] | null,
    note: string,
  ) => Promise<{ theirs: string; message: string }[] | null>
  compareProposal: (p: Proposal) => Promise<void>
}

const RECOVERY = 'od-recovery'
const recovery = (() => {
  try {
    const r = JSON.parse(localStorage.getItem(RECOVERY) ?? 'null')
    return r?.doc?.format === 'opendynamics-model' ? (r as { doc: Doc; file: FileRef | null }) : null
  } catch {
    return null
  }
})()

let clip: D.Clip | null = null
let toastId = 1
let checkTimer = 0
let saveTimer = 0
let liveTimer = 0
let runNumber = 1

export const useStore = create<State & Actions>((set, get) => {
  const scheduleCheck = () => {
    clearTimeout(checkTimer)
    checkTimer = window.setTimeout(async () => {
      const { doc, revision, file } = get()
      if (!Object.keys(doc.blocks).length)
        return set({
          diagnostics: [],
          terminals: {},
          equations: {},
          loadFlow: null,
          checkedRevision: revision,
        })
      try {
        const r = await engine.call('check', { model: doc, revision, file })
        if (r.revision === get().revision)
          set({
            diagnostics: r.diagnostics,
            terminals: r.terminals,
            equations: r.equations,
            loadFlow: r.flow,
            checkedRevision: revision,
          })
      } catch {
        /* reported by the connection state */
      }
    }, 60)
  }
  const writeRecovery = () => {
    clearTimeout(saveTimer)
    const { doc, file, savedDoc } = get()
    try {
      if (doc === savedDoc || !Object.keys(doc.blocks).length) localStorage.removeItem(RECOVERY)
      else localStorage.setItem(RECOVERY, JSON.stringify({ doc, file }))
    } catch {
      /* storage full or blocked: saving to a file still works */
    }
  }
  const scheduleRecovery = () => {
    clearTimeout(saveTimer)
    saveTimer = window.setTimeout(writeRecovery, 250)
  }
  const edit = (f: (d: Doc, path: string) => Doc) => {
    const s = get()
    const d = f(s.doc, s.path)
    if (d !== s.doc) s.commit(d)
  }

  let shareTimer = 0
  const share = () => {
    clearTimeout(shareTimer)
    shareTimer = window.setTimeout(() => {
      const s = get()
      if (s.invited)
        engine
          .call('share', {
            on: true,
            model: s.doc,
            file: s.file,
            selected: s.selected.map((id) => D.join(s.path, id)),
          })
          .catch(() => {})
    }, 120)
  }
  setTimeout(() =>
    useStore.subscribe((s, p) => {
      if (s.invited && (s.doc !== p.doc || s.selected !== p.selected || !p.invited)) share()
    }),
  )

  const setCatalog = (c: BlockType[]) => {
    const { catalog, recovered } = get()
    set({ catalog: c, types: Object.fromEntries(c.map((b) => [b.type, b])) })
    // a diagram from last time comes into view as soon as its blocks can be drawn
    if (!catalog.length && recovered) set({ focusRequest: { path: '', n: Date.now() } })
  }
  // The built-in blocks come with the editor, so a diagram can be drawn while Julia is still starting.
  fetch('/catalog.json')
    .then((r) => r.json())
    .then((c) => {
      if (!get().catalog.length) setCatalog(c)
    })
    .catch(() => {
      /* the engine sends it anyway */
    })

  engine.on((m) => {
    if (m.event === 'state') {
      set({ engine: m.state })
      if (m.state === 'ready') {
        engine.call('hello').then((hello) => set({ hello }))
        engine.call<BlockType[]>('catalog').then(setCatalog)
        scheduleCheck()
        if (get().invited) share()
      }
    } else if (m.event === 'welcome') {
      set({ invited: !!m.invited })
    } else if (m.event === 'proposal') {
      set({ proposals: [...get().proposals, m.proposal] })
    } else if (m.event === 'progress' && get().job?.id === m.runId) {
      set({ job: { ...get().job!, fraction: m.fraction } })
    } else if (m.event === 'worker-exit') {
      set({ running: null, runs: [], current: null, job: null, proposals: [], preview: null })
      get().toast(
        m.restarting
          ? 'The engine stopped and is restarting. Your diagram is unchanged; run it again when it is ready.'
          : 'The engine keeps stopping. Restart OpenDynamics Studio.',
        'error',
      )
    } else if (get().running?.id === m.runId) {
      if (m.event === 'progress') set({ running: { ...get().running!, fraction: m.fraction } })
      if (m.event === 'phase') set({ running: { ...get().running!, phase: m.phase } })
    }
  })

  const first = recovery?.doc ?? D.emptyDoc()
  return {
    engine: engine.state,
    hello: null,
    catalog: [],
    types: {},
    doc: first,
    past: [],
    future: [],
    revision: 1,
    savedDoc: recovery ? null : first,
    file: recovery?.file ?? null,
    path: '',
    selected: [],
    selectedWires: [],
    terminals: {},
    equations: {},
    loadFlow: null,
    showFlow: true,
    diagnostics: [],
    checkedRevision: 0,
    runs: [],
    current: null,
    running: null,
    live: false,
    tab: 'scopes',
    dock: true,
    dialog: null,
    toasts: [],
    theme:
      (localStorage.getItem('od-theme') as 'light' | 'dark') ??
      (matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light'),
    picked: [],
    cursor: { a: null, b: null },
    focusRequest: null,
    recovered: !!recovery,
    overwrite: false,
    verification: null,
    job: null,
    plotRange: null,
    invited: false,
    proposals: [],
    preview: null,

    set: (p) => set(p),
    commit: (doc) => {
      const s = get()
      set({ doc, past: [...s.past.slice(-199), s.doc], future: [], revision: s.revision + 1 })
      scheduleCheck()
      scheduleRecovery()
      if (s.live && D.mathKey(doc) !== D.mathKey(s.doc)) {
        clearTimeout(liveTimer)
        liveTimer = window.setTimeout(() => get().run(), 30)
      }
    },
    undo: () => {
      const s = get()
      if (!s.past.length) return
      set({
        doc: s.past.at(-1)!,
        past: s.past.slice(0, -1),
        future: [s.doc, ...s.future],
        revision: s.revision + 1,
        path: D.graphAt(s.past.at(-1)!, s.path) === (s.past.at(-1) as unknown) ? '' : s.path,
      })
      scheduleCheck()
      scheduleRecovery()
    },
    redo: () => {
      const s = get()
      if (!s.future.length) return
      set({ doc: s.future[0], future: s.future.slice(1), past: [...s.past, s.doc], revision: s.revision + 1 })
      scheduleCheck()
      scheduleRecovery()
    },
    load: (doc, file) => {
      set({
        doc,
        file,
        savedDoc: file ? doc : null,
        past: [],
        future: [],
        revision: get().revision + 1,
        path: '',
        selected: [],
        selectedWires: [],
        runs: [],
        current: null,
        picked: [],
        cursor: { a: null, b: null },
        dialog: null,
        recovered: false,
        terminals: {},
        diagnostics: [],
        tab: 'scopes',
        verification: null,
        plotRange: null,
        preview: null,
      })
      runNumber = 1
      scheduleCheck()
      scheduleRecovery()
      set({ focusRequest: { path: '', n: Date.now() } })
    },
    select: (selected, selectedWires = []) => set({ selected, selectedWires }),
    enter: (path) =>
      set({ path, selected: [], selectedWires: [], focusRequest: { path: '', n: Date.now() } }),
    add: (type, x, y, params, wire) => {
      const s = get(),
        def = s.types[type]
      if (!def) return null
      let [d, id] = D.addBlock(s.doc, s.path, def, Math.round(x / 10) * 10, Math.round(y / 10) * 10, params)
      if (wire) {
        const term = { ...allTerminals(s), [D.join(s.path, id)]: def }
        const port = [...def.inputs, ...def.outputs.filter((p) => !p.probe)].find(
          (p) => !D.connectionProblem(D.graphAt(d, s.path), term, s.path, wire, { block: id, port: p.name }),
        )
        if (port) d = D.connect(d, s.path, term, wire, { block: id, port: port.name })
      }
      s.commit(d)
      set({ selected: [id], selectedWires: [] })
      return id
    },
    addGround: (block) => {
      if (get().path !== D.parentOf(block)) get().enter(D.parentOf(block))
      const s = get(),
        id = D.leafOf(block),
        term = allTerminals(s)[block],
        pins = [...(term?.inputs ?? []), ...(term?.outputs ?? [])].filter(
          (p) => p.kind === 'electrical' && !p.probe,
        ),
        pin = pins.find((p) => p.name === 'n') ?? pins.at(-1),
        place = s.doc.layout[block]
      if (pin)
        s.add(
          'electrical.ground',
          (place?.x ?? 0) + 60,
          (place?.y ?? 0) + 110,
          {},
          { block: id, port: pin.name },
        )
    },
    connect: (a, b) => {
      const s = get()
      const why = D.connectionProblem(D.graphAt(s.doc, s.path), allTerminals(s), s.path, a, b)
      if (why) {
        if (why !== 'Same terminal' && why !== 'Already connected') s.toast(why + '.', 'error')
        return
      }
      edit((d, p) => D.connect(d, p, allTerminals(s), a, b))
    },
    removeSelected: () => {
      const s = get()
      if (!s.selected.length && !s.selectedWires.length) return
      edit((d, p) => D.removeItems(d, p, s.selected, s.selectedWires))
      set({ selected: [], selectedWires: [] })
    },
    copy: () => {
      const s = get()
      if (s.selected.length) clip = D.copyItems(s.doc, s.path, s.selected)
    },
    cut: () => {
      get().copy()
      get().removeSelected()
    },
    paste: () => {
      const s = get()
      if (!clip) return
      const [d, ids] = D.pasteItems(s.doc, s.path, clip)
      clip = D.copyItems(d, s.path, ids)
      s.commit(d)
      set({ selected: ids, selectedWires: [] })
    },
    duplicate: () => {
      const s = get()
      if (!s.selected.length) return
      const [d, ids] = D.pasteItems(s.doc, s.path, D.copyItems(s.doc, s.path, s.selected))
      s.commit(d)
      set({ selected: ids, selectedWires: [] })
    },
    group: () => {
      const s = get()
      const r = D.groupItems(s.doc, s.path, s.selected, allTerminals(s))
      if (!r) return
      s.commit(r[0])
      set({ selected: [r[1]], selectedWires: [] })
    },
    flip: () => {
      const s = get()
      if (!s.selected.length) return
      edit((d, p) =>
        s.selected.reduce(
          (q, id) => D.setPlace(q, D.join(p, id), { flip: !q.layout[D.join(p, id)]?.flip }),
          d,
        ),
      )
    },
    nudge: (dx, dy) => {
      const s = get()
      if (!s.selected.length) return
      edit((d, p) =>
        D.moveBlocks(
          d,
          p,
          Object.fromEntries(
            s.selected.map((id) => {
              const q = d.layout[D.join(p, id)] ?? { x: 0, y: 0 }
              return [id, { x: q.x + dx, y: q.y + dy }]
            }),
          ),
        ),
      )
    },
    setParam: (path, name, v) => edit((d) => D.setParam(d, path, name, v)),

    run: async () => {
      const s = get()
      if (s.running) {
        if (!s.live) return
        engine.call('cancel', { runId: s.running.id }).catch(() => {})
      }
      const id = crypto.randomUUID()
      const { doc, revision, file } = s
      const key = D.mathKey(doc)
      set({ running: { id, phase: 'compiling', fraction: 0, started: performance.now() } })
      const t0 = performance.now()
      try {
        const r = await engine.call<RunSummary>('run', { model: doc, runId: id, revision, file })
        if (get().running?.id !== id) return // a newer run has replaced this one
        const kept = get().runs.filter((q) => q.pinned)
        const used = new Set(kept.map((q) => q.slot))
        let slot = 0
        while (used.has(slot)) slot++
        const run: Run = {
          ...r,
          label: `Run ${runNumber++}`,
          slot,
          pinned: false,
          mathKey: key,
          elapsed: performance.now() - t0,
        }
        set({ runs: [...kept, run], current: id, running: null })
        if (r.status === 'failed' || r.status === 'infeasible') {
          s.toast(r.message, 'error')
        }
        const st = get()
        if (st.tab === 'problems' || st.tab === 'equations') set({ tab: 'scopes' })
      } catch (e) {
        if (get().running?.id === id) set({ running: null })
        const diags = e instanceof EngineError ? e.diagnostics : []
        if (diags.length) set({ diagnostics: diags, tab: 'problems', dock: true })
        else s.toast((e as Error).message, 'error')
      }
    },
    stop: () => {
      const r = get().running
      if (r) engine.call('cancel', { runId: r.id }).catch(() => {})
    },
    pin: (id, on) =>
      set({
        runs: get()
          .runs.map((r) => (r.runId === id ? { ...r, pinned: on } : r))
          .filter((r) => r.pinned || r.runId === get().current),
      }),
    renameRun: (id, label) => set({ runs: get().runs.map((r) => (r.runId === id ? { ...r, label } : r)) }),
    toast: (text, tone = 'info') => {
      const id = toastId++
      set({ toasts: [...get().toasts.slice(-3), { id, text, tone }] })
      setTimeout(
        () => set({ toasts: get().toasts.filter((t) => t.id !== id) }),
        tone === 'error' ? 9000 : 4000,
      )
    },
    locate: (path) => {
      const s = get()
      if (!D.blockAt(s.doc, path)) return
      set({
        path: D.parentOf(path),
        selected: [D.leafOf(path)],
        selectedWires: [],
        focusRequest: { path, n: Date.now() },
      })
    },
    save: async (as, overwrite) => {
      const s = get()
      const path = as ?? (s.file?.source === 'home' ? s.file.path : undefined)
      if (!path) {
        set({ dialog: 'save' })
        return false
      }
      const doc = s.doc
      try {
        const r = await engine.call('save', { path, model: doc, overwrite: overwrite ?? !as })
        set({
          savedDoc: doc,
          file: { path: r.path, source: 'home' },
          dialog: null,
          recovered: false,
          overwrite: false,
        })
        writeRecovery() // at once: a page reloaded right after saving must not call the model unsaved
        scheduleRecovery()
        s.toast(`Saved ${r.path}`)
        return true
      } catch (e) {
        if (e instanceof EngineError && e.diagnostics[0]?.code === 'exists') set({ overwrite: true })
        else s.toast((e as Error).message, 'error')
        return false
      }
    },
    open: async (f) => {
      try {
        const r = await engine.call('open', { path: f.path, source: f.source })
        get().load(r.model, f)
      } catch (e) {
        get().toast((e as Error).message, 'error')
      }
    },

    work: async <T>(label: string, method: string, params: Record<string, unknown>) => {
      const s = get(),
        id = crypto.randomUUID()
      if (s.job) return null
      set({ job: { id, label, fraction: 0 } })
      try {
        return await engine.call<T>(method, { model: s.doc, file: s.file, jobId: id, ...params })
      } catch (e) {
        get().toast((e as Error).message, 'error')
        return null
      } finally {
        if (get().job?.id === id) set({ job: null })
      }
    },
    verify: async () => {
      const doc = get().doc,
        key = D.mathKey(doc) + checkKey(doc)
      const result = await get().work<Verification>('Checking', 'verify', {})
      if (result) set({ verification: { key, result } })
    },
    runVariant: async (doc, label) => {
      const id = crypto.randomUUID(),
        t0 = performance.now()
      try {
        const r = await engine.call<RunSummary>('run', {
          model: doc,
          runId: id,
          revision: -1,
          file: get().file,
        })
        const runs = get().runs.filter((q) => q.label !== label),
          used = new Set(runs.map((q) => q.slot))
        let slot = 0
        while (used.has(slot)) slot++
        const run: Run = {
          ...r,
          label,
          slot,
          pinned: true,
          variant: true,
          mathKey: D.mathKey(doc),
          elapsed: performance.now() - t0,
        }
        set({ runs: [...runs, run], current: get().current ?? id })
        return run
      } catch (e) {
        get().toast((e as Error).message, 'error')
        return null
      }
    },
    showCase: async (v) => {
      const s = get(),
        e = experimentOf(s.doc),
        varied = Object.keys(v.set ?? {}).length > 0
      const doc = {
        ...applySet(s.doc, v.set ?? {}),
        experiment: { ...s.doc.experiment, ...((e.run as Record<string, Json>) ?? {}) },
      }
      const run = await get().runVariant(doc, varied ? 'Worst case' : 'Checked')
      if (!run) return
      const own = new Set(run.signals.map((q) => q.name)),
        names = signalsIn(v.signal, (n) => (own.has(n) ? n : run.aliases?.[n])),
        t1 = Number(doc.experiment.tStop),
        t0 = Number(doc.experiment.tStart ?? 0),
        w = (t1 - t0) * 0.08
      set({
        tab: 'signals',
        dock: true,
        picked: names.slice(0, 8),
        plotRange:
          v.at != null && v.status !== 'passed'
            ? { a: Math.max(t0, v.at - w), b: Math.min(t1, v.at + w), n: Date.now() }
            : null,
        cursor: { a: v.at, b: null },
      })
    },
    arrange: async () => {
      const s = get()
      try {
        const r = await engine.call('arrange', { model: s.doc, file: s.file })
        if (get().doc === s.doc) {
          s.commit({ ...s.doc, layout: r.model.layout })
          set({ focusRequest: { path: '', n: Date.now() } })
        }
      } catch (e) {
        s.toast((e as Error).message, 'error')
      }
    },

    invite: async (on) => {
      try {
        await engine.call('agent.invite', { on })
        if (!on) await engine.call('share', { on: false })
        set({
          invited: on,
          proposals: on ? get().proposals : [],
          preview: on ? get().preview : null,
          dialog: on ? 'agent' : get().dialog,
        })
      } catch (e) {
        get().toast((e as Error).message, 'error')
      }
    },
    look: async (p, side = 'proposed') => {
      if (!p) return set({ preview: null })
      const s = get(),
        doc = side === 'proposed' ? p.model : s.doc,
        marks: Record<string, Mark> = {},
        wires: Record<string, Mark> = {}
      for (const c of p.changes) {
        if (c.cosmetic) continue
        if (c.kind === 'block-added' || c.kind === 'block-removed')
          marks[c.block!] = c.kind === 'block-added' ? 'added' : 'removed'
        else if (c.kind === 'parameter') marks[c.block!] ??= 'changed'
      }
      const ends = (g: Doc) =>
        new Map(
          Object.entries(g.wires).map(([id, w]) => [
            `${w.from.block}.${w.from.port}>${w.to.block}.${w.to.port}`,
            id,
          ]),
        )
      const [a, b] = [ends(s.doc), ends(p.model)]
      for (const [k, id] of side === 'proposed' ? b : a)
        if (!(side === 'proposed' ? a : b).has(k)) wires[id] = side === 'proposed' ? 'added' : 'removed'
      const old = s.preview,
        same = old?.id === p.id && old.side === side
      if (old?.id !== p.id) set(withoutComparison(s)) // runs of another proposal must not stand beside this one
      set({
        preview: {
          id: p.id,
          side,
          doc,
          terminals: same ? old.terminals : side === 'now' ? s.terminals : {},
          marks,
          wires,
        },
        selected: [],
        selectedWires: [],
        path: '',
        focusRequest: { path: '', n: Date.now() },
      })
      if (side === 'proposed') {
        const r = await engine.call('check', { model: doc, revision: 0, file: s.file }).catch(() => null),
          now = get().preview
        if (r && now?.id === p.id && now.side === side) set({ preview: { ...now, terminals: r.terminals } })
      }
    },
    decide: async (id, decision, keys, note) => {
      const s = get()
      try {
        if (decision === 'accepted') {
          const r = await engine.call('proposal.apply', {
            id,
            model: s.doc,
            file: s.file,
            ...(keys ? { changes: keys } : {}),
          })
          if (r.conflicts.length) return r.conflicts
          if (get().doc !== s.doc) {
            s.toast('The diagram changed while the proposal was applied. Accept again.', 'error')
            return null
          }
          set({ preview: null })
          get().commit(r.model)
          if (r.verification)
            set({ verification: { key: D.mathKey(r.model) + checkKey(r.model), result: r.verification } })
          s.toast(
            r.verification && r.verification.status !== 'passed'
              ? 'Applied. Not every check passes; see Checks.'
              : 'Applied. Undo with Ctrl Z.',
          )
        }
        await engine.call('proposal.decide', { id, decision, note })
        set({
          preview: null,
          proposals: get().proposals.map((p) => (p.id === id ? { ...p, status: decision, note } : p)),
          ...withoutComparison(get()),
        })
      } catch (e) {
        s.toast((e as Error).message, 'error')
      }
      return null
    },
    compareProposal: async (p) => {
      const s = get()
      const [a, b] = [await s.runVariant(s.doc, 'Now'), await s.runVariant(p.model, 'Proposed')]
      if (a && b) set({ current: a.runId, tab: 'scopes', dock: true })
    },
  }
})

/** Terminals from the last check, or the type's defaults for blocks the engine has not seen yet. */
export function allTerminals(
  s: Pick<State, 'terminals' | 'types' | 'doc' | 'path'>,
): Record<string, Terminals> {
  const g = D.graphAt(s.doc, s.path)
  const r: Record<string, Terminals> = {}
  for (const [id, b] of Object.entries(g.blocks)) {
    const full = D.join(s.path, id)
    const t = s.terminals[full] ?? s.types[b.type]
    if (b.type === 'core.subsystem' && !s.terminals[full]) r[full] = boundary(b.graph!)
    else if (t) r[full] = t
  }
  return r
}
const boundary = (g: Doc | { blocks: Doc['blocks'] }): Terminals => {
  const side = (type: string) =>
    Object.entries(g.blocks)
      .filter(([, b]) => b.type === type)
      .map(([id, b]) => ({
        name: id,
        label: String(b.params?.label ?? b.name),
        kind: (b.params?.kind ?? 'signal') as 'signal',
        width: 0,
        unit: '',
        probe: false,
        optional: true,
        doc: '',
      }))
  return { inputs: side('core.inport'), outputs: side('core.outport') }
}

/** The runs named Now and Proposed belong to one proposal and go with it. */
function withoutComparison(s: State) {
  const runs = s.runs.filter((r) => !(r.variant && (r.label === 'Now' || r.label === 'Proposed')))
  return { runs, current: runs.some((r) => r.runId === s.current) ? s.current : (runs.at(-1)?.runId ?? null) }
}

export const currentRun = (s: State) => s.runs.find((r) => r.runId === s.current) ?? null
export const isDirty = (s: State) => s.doc !== s.savedDoc && (s.past.length > 0 || s.recovered)
engine.connect()
