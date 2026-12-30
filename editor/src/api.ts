// Connection to the local engine. One socket, JSON messages, replies matched by id.
type Listener = (msg: any) => void
type State = 'connecting' | 'starting' | 'ready' | 'lost' | 'denied'

export class EngineError extends Error {
  constructor(
    message: string,
    public diagnostics: any[] = [],
  ) {
    super(message)
  }
}

const token = (() => {
  const m = /token=([a-z0-9]+)/.exec(location.hash)
  if (m) {
    sessionStorage.setItem('od-token', m[1])
    history.replaceState(null, '', location.pathname)
    return m[1]
  }
  return sessionStorage.getItem('od-token') ?? ''
})()

class Engine {
  state: State = 'connecting'
  private ws: WebSocket | null = null
  private next = 1
  private client = Math.random().toString(36).slice(2, 10) // replies go to every open tab; each knows its own
  private waiting = new Map<string, { ok: (v: any) => void; fail: (e: Error) => void }>()
  private listeners = new Set<Listener>()
  private backlog: string[] = []
  private retry = 300

  connect() {
    const ws = new WebSocket(`ws://${location.host}/ws`)
    this.ws = ws
    ws.onopen = () => ws.send(JSON.stringify({ token }))
    ws.onmessage = (e) => this.receive(JSON.parse(e.data))
    ws.onclose = () => {
      this.ws = null
      this.failAll('The connection to the engine was lost.')
      if (this.state === 'denied') return
      this.set('lost')
      setTimeout(() => this.connect(), (this.retry = Math.min(this.retry * 2, 4000)))
    }
  }
  on(f: Listener) {
    this.listeners.add(f)
    return () => {
      this.listeners.delete(f)
    }
  }
  private emit(m: any) {
    this.listeners.forEach((f) => f(m))
  }
  private set(s: State) {
    this.state = s
    this.emit({ event: 'state', state: s })
  }
  private failAll(why: string) {
    this.waiting.forEach((w) => w.fail(new EngineError(why)))
    this.waiting.clear()
  }
  private receive(m: any) {
    if (m.event === 'welcome') {
      this.retry = 300
      this.emit(m)
      this.set(m.ready ? 'ready' : 'starting')
      this.backlog.splice(0).forEach((s) => this.ws?.send(s))
    } else if (m.event === 'denied') this.set('denied')
    else if (m.event === 'ready') this.set('ready')
    else if (m.event === 'worker-exit') {
      this.failAll('The engine stopped unexpectedly.')
      this.set(m.restarting ? 'starting' : 'lost')
      this.emit(m)
    } else if (m.event) this.emit(m)
    else {
      const w = this.waiting.get(m.id)
      if (!w) return
      this.waiting.delete(m.id)
      if (m.error) w.fail(new EngineError(m.error.message, m.error.diagnostics))
      else w.ok(m.result)
    }
  }
  call<T = any>(method: string, params: Record<string, unknown> = {}): Promise<T> {
    const id = `${this.client}-${this.next++}`
    const text = JSON.stringify({ id, method, params })
    return new Promise((ok, fail) => {
      this.waiting.set(id, { ok, fail })
      if (this.ws?.readyState === 1 && this.state !== 'connecting') this.ws.send(text)
      else this.backlog.push(text)
    })
  }
}
export const engine = new Engine()
