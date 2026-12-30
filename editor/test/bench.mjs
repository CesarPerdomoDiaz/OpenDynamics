// Editor benchmarks in a real browser: first use, gain tuning, large canvas.
//   node test/bench.mjs [cold|tuning|canvas]       (julia must be on the PATH; nothing else should be running)
import { chromium } from '@playwright/test'
import { spawn, spawnSync } from 'node:child_process'
import { mkdirSync, rmSync, writeFileSync } from 'node:fs'
import { cpus, totalmem, version } from 'node:os'
const want = process.argv.slice(2).length ? process.argv.slice(2) : ['cold', 'tuning', 'canvas']
const OUT = '../test/benchmarks/results',
  HOME = '../build/bench-home'
const q = (v, p) => {
  const s = [...v].sort((a, b) => a - b),
    k = (s.length - 1) * p,
    i = Math.floor(k)
  return s[i] + (k - i) * ((s[i + 1] ?? s[i]) - s[i])
}
const stats = (raw) => ({
  n: raw.length,
  median: q(raw, 0.5),
  p95: q(raw, 0.95),
  min: Math.min(...raw),
  max: Math.max(...raw),
  std: Math.sqrt(
    raw.reduce((a, v) => a + (v - raw.reduce((x, y) => x + y) / raw.length) ** 2, 0) /
      Math.max(1, raw.length - 1),
  ),
  raw,
})
const git = spawnSync('git', ['rev-parse', '--short', 'HEAD']).stdout.toString().trim()
const save = (name, d) =>
  writeFileSync(
    `${OUT}/${name}.json`,
    JSON.stringify(
      {
        ...d,
        environment: {
          cpu: cpus()[0].model,
          memoryGiB: +(totalmem() / 2 ** 30).toFixed(1),
          os: version(),
          node: process.version,
          revision: git,
          viewport: '1440x900',
        },
      },
      null,
      1,
    ),
  )
const show = (n, s) =>
  console.log(
    `${n}: median ${s.median.toFixed(1)}, p95 ${s.p95.toFixed(1)}, min ${s.min.toFixed(1)}, max ${s.max.toFixed(1)} (n = ${s.n})`,
  )
let port = 8611
async function launch() {
  const p0 = performance.now(),
    my = port++
  const server = spawn(
    'julia',
    ['--startup-file=no', '--project=server', 'server/server.jl', '--port', String(my), '--no-browser'],
    {
      stdio: 'ignore',
      env: {
        ...process.env,
        OPENDYNAMICS_TOKEN: 'testtoken',
        OPENDYNAMICS_TEST: '1',
        OPENDYNAMICS_HOME: HOME,
        OPENDYNAMICS_PLUGINS: HOME + '/plugins.json',
      },
    },
  )
  const browser = await chromium.launch({ channel: 'chrome' })
  const page = await (await browser.newContext({ viewport: { width: 1440, height: 900 } })).newPage()
  for (;;) {
    try {
      await page.goto(`http://127.0.0.1:${my}/#token=testtoken`)
      break
    } catch {
      await new Promise((r) => setTimeout(r, 25))
    }
  }
  await page.waitForFunction(
    () => window.studio?.state().catalog.length > 20 && document.querySelector('[data-testid=canvas]'),
    null,
    { polling: 16, timeout: 90000 },
  )
  const canvas = performance.now() - p0
  return {
    page,
    p0,
    canvas,
    close: async () => {
      await browser.close()
      server.kill()
      if (process.platform === 'win32') spawnSync('taskkill', ['/pid', String(server.pid), '/t', '/f'])
      await new Promise((r) => setTimeout(r, 800))
    },
  }
}
const open = async (page, path) => {
  await page.getByRole('button', { name: 'File', exact: true }).click()
  await page.getByText('Examples…', { exact: true }).click()
  await page.getByTestId(`file-${path}.od.json`).click()
  await page.waitForFunction(
    () => {
      const s = window.studio.state()
      return s.dialog === null && Object.keys(s.doc.blocks).length > 0
    },
    null,
    { polling: 16 },
  )
}
// a result is on screen when the run is in the store and the plot has painted: two animation frames later
const plotted = (page, before) =>
  page.waitForFunction(
    (b) => {
      const s = window.studio.state()
      return !s.running && s.current !== b && document.querySelector('.uplot canvas')
    },
    before,
    { polling: 'raf', timeout: 90000 },
  )
rmSync(HOME, { recursive: true, force: true })
mkdirSync(HOME, { recursive: true })
mkdirSync(OUT, { recursive: true })

if (want.includes('cold')) {
  const canvas = [],
    first = [],
    compute = []
  for (let i = 0; i < 6; i++) {
    const s = await launch()
    await open(s.page, 'labs/lab1-solution')
    const t = performance.now()
    await s.page.getByTestId('run').click()
    await plotted(s.page, null)
    canvas.push(s.canvas)
    compute.push(performance.now() - t)
    first.push(performance.now() - s.p0)
    await s.close()
  }
  const d = {
    launches: 6,
    note: 'Six new processes; the operating system file cache is warm after the first.',
    launcherToCanvasMs: stats(canvas),
    launcherToFirstPlotMs: stats(first),
    runClickToPlotMs: stats(compute),
  }
  save('first-use', d)
  show('launcher to canvas [ms]', d.launcherToCanvasMs)
  show('launcher to first plot [ms]', d.launcherToFirstPlotMs)
  show('first run click to plot [ms]', d.runClickToPlotMs)
}
if (want.includes('tuning')) {
  const s = await launch(),
    page = s.page
  await open(page, 'labs/lab1-solution')
  await page.getByTestId('run').click()
  await plotted(page, null)
  await page.getByTestId('block-gain').click()
  const field = page.getByTestId('param-K'),
    raw = [],
    programs = new Set(),
    rebuilds = []
  for (let i = 0; i < 60; i++) {
    const before = await page.evaluate(() => window.studio.state().current)
    await field.fill(String(2 + i / 10))
    // timed inside the page: from the committed edit and the run command to the painted plot
    const ms = await page.evaluate(
      async ([b]) => {
        const el = document.querySelector('[data-testid="param-K"]'),
          st = window.studio
        const t0 = performance.now()
        el.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true }))
        el.blur()
        document.querySelector('[data-testid=run]').click()
        while (st.state().running || st.state().current === b)
          await new Promise((r) => {
            const c = new MessageChannel()
            c.port1.onmessage = r
            c.port2.postMessage(0)
          })
        await new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)))
        return performance.now() - t0
      },
      [before],
    )
    const r = await page.evaluate(() => {
      const s = window.studio.state(),
        r = s.runs.find((q) => q.runId === s.current)
      return { meta: r.meta, K: s.doc.blocks.gain.params.K }
    })
    if (Math.abs((Array.isArray(r.K) ? r.K[0] : r.K) - (2 + i / 10)) > 1e-12)
      throw new Error('the edit did not reach the model')
    if (i >= 10) {
      raw.push(ms)
      programs.add(r.meta.program)
      rebuilds.push(r.meta.structuralCacheHit ? 0 : 1)
    }
  }
  const d = {
    edits: 50,
    warmup: 10,
    samples: 501,
    editToPlotMs: stats(raw),
    structuralRebuilds: rebuilds.reduce((a, b) => a + b),
    programs: [...programs],
  }
  save('tuning', d)
  show('edit to plot [ms]', d.editToPlotMs)
  console.log(`structural rebuilds: ${d.structuralRebuilds}, distinct programs: ${programs.size}`)
  await s.close()
}
if (want.includes('canvas')) {
  const s = await launch(),
    page = s.page
  // 500 blocks and 750 wires: 125 columns of gain, sum, gain, sum
  const blocks = {},
    wires = {},
    layout = {},
    w = (a, b, p) => {
      wires[`${a}--${b}-${p}`] = { from: { block: a, port: 'y' }, to: { block: b, port: p } }
    }
  for (let i = 0; i < 125; i++)
    for (let j = 0; j < 4; j++) {
      const id = `b${i}_${j}`
      blocks[id] = {
        type: j % 2 ? 'control.sum' : 'control.gain',
        version: 1,
        name: id,
        params: j % 2 ? { signs: '++' } : { K: 0.5 },
      }
      layout[id] = { x: (i % 25) * 420 + j * 100, y: Math.floor(i / 25) * 240 + (j % 2) * 90 }
    }
  for (let i = 0; i < 125; i++) {
    w(`b${i}_0`, `b${i}_1`, 'u1')
    w(`b${i}_2`, `b${i}_1`, 'u2')
    w(`b${i}_2`, `b${i}_3`, 'u1')
    w(`b${i}_0`, `b${i}_3`, 'u2')
    w(`b${(i + 124) % 125}_1`, `b${i}_0`, 'u')
    w(`b${(i + 124) % 125}_3`, `b${i}_2`, 'u')
  }
  const text = JSON.stringify({
    format: 'opendynamics-model',
    formatVersion: 2,
    id: 'large',
    name: 'large',
    blocks,
    wires,
    layout,
    experiment: { tStop: 1 },
  })
  console.log(Object.keys(blocks).length, 'blocks', Object.keys(wires).length, 'wires')
  writeFileSync(`${HOME}/large.od.json`, text)
  await page.getByRole('button', { name: 'File', exact: true }).click()
  await page.getByText('Open…', { exact: true }).click()
  await page.getByTestId('file-large.od.json').click()
  await page.waitForFunction(() => Object.keys(window.studio.state().doc.blocks).length === 500, null, {
    polling: 16,
  })
  await page.waitForTimeout(3000)
  const drawn = await page.evaluate(() => [
    document.querySelectorAll('.react-flow__node').length,
    document.querySelectorAll('.react-flow__edge').length,
  ])
  const box = await page.getByTestId('canvas').boundingBox()
  const record = () =>
    page.evaluate(() => {
      window.__f = []
      let l = performance.now()
      window.__go = true
      const f = (t) => {
        window.__f.push(t - l)
        l = t
        window.__go && requestAnimationFrame(f)
      }
      requestAnimationFrame((t) => {
        l = t
        requestAnimationFrame(f)
      })
    })
  const stop = () =>
    page.evaluate(() => {
      window.__go = false
      return window.__f
    })
  const cx = box.x + box.width / 2,
    cy = box.y + box.height / 2
  const pan = async () => {
    await page.mouse.move(cx, box.y + box.height - 12)
    await page.mouse.down({ button: 'middle' })
    await record()
    for (let k = 0; k < 180; k++)
      await page.mouse.move(
        cx + 200 * Math.sin(k / 15),
        box.y + box.height - 12 - 100 * Math.abs(Math.sin(k / 20)),
      )
    const f = await stop()
    await page.mouse.up({ button: 'middle' })
    return f
  }
  const drag = async () => {
    await page.waitForFunction(() => document.querySelectorAll('.react-flow__node').length > 0)
    const id = await page.evaluate(
      ([x, y]) =>
        [...document.querySelectorAll('.react-flow__node')]
          .map((n) => [n.getAttribute('data-id'), n.getBoundingClientRect()])
          .sort((a, b) => Math.hypot(a[1].x - x, a[1].y - y) - Math.hypot(b[1].x - x, b[1].y - y))[0][0],
      [cx, cy],
    )
    const b = await page.locator(`.react-flow__node[data-id="${id}"]`).boundingBox(),
      at0 = await page.evaluate((i) => ({ ...window.studio.state().doc.layout[i] }), id)
    await page.mouse.move(b.x + b.width / 2, b.y + b.height / 2)
    await page.mouse.down()
    await record()
    for (let k = 1; k <= 180; k++)
      await page.mouse.move(
        b.x + b.width / 2 + 120 * Math.sin(k / 12),
        b.y + b.height / 2 + 60 * Math.sin(k / 9),
      )
    const f = await stop()
    await page.mouse.up()
    const at1 = await page.evaluate((i) => window.studio.state().doc.layout[i], id)
    if (at0.x === at1.x && at0.y === at1.y) throw new Error('the drag moved nothing')
    return f
  }
  const d = { blocks: 500, wires: 750, drawn, cases: {} }
  for (const view of ['whole diagram', 'working zoom']) {
    if (view === 'working zoom') {
      await page.evaluate(() => window.studio.state().set({ focusRequest: { path: 'b62_1', n: 1e6 } }))
      await page.waitForTimeout(1000)
      const z = await page.evaluate(
        () => new DOMMatrix(getComputedStyle(document.querySelector('.react-flow__viewport')).transform).a,
      )
      if (z < 0.95) throw new Error(`still at zoom ${z}`)
    } else await page.screenshot({ path: '../build/evidence/canvas-500.png' })
    d.cases[view] = {
      zoom: await page.evaluate(
        () => new DOMMatrix(getComputedStyle(document.querySelector('.react-flow__viewport')).transform).a,
      ),
      panFrameMs: stats(await pan()),
      dragFrameMs: stats(await drag()),
    }
    show(`${view}, pan frame [ms]`, d.cases[view].panFrameMs)
    show(`${view}, drag frame [ms]`, d.cases[view].dragFrameMs)
  }
  await page.screenshot({ path: '../build/evidence/canvas-near.png' })
  save('canvas', d)
  await s.close()
}
