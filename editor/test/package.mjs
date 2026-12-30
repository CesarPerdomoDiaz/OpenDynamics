// Clean-machine test of a built package: moves it to a folder with spaces and accents, gives it an empty user
// profile, no Julia, Node or Git on the PATH and no network, then does both labs and replays them headlessly.
//   node test/package.mjs ../build/package/OpenDynamicsStudio-0.1.0-windows-x86_64
import { chromium } from '@playwright/test'
import { spawn, spawnSync } from 'node:child_process'
import { existsSync, mkdirSync, readdirSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'
const win = process.platform === 'win32',
  from = resolve(process.argv[2]),
  base = resolve('../build/clean install é'),
  app = `${base}/Open Dynamics`,
  user = `${base}/user`
const results = [],
  check = (name, pass, detail = '') => {
    results.push({ name, pass: !!pass, detail: String(detail) })
    console.log(pass ? 'pass ' : 'FAIL ', name, detail)
  }
rmSync(user, { recursive: true, force: true })
mkdirSync(`${user}/AppData/Local/Temp`, { recursive: true })
if (existsSync(app)) throw new Error(`${app} exists: move the package back first`)
renameSync(from, app)
// every request that leaves this computer would go to a closed local port
const dead = 'http://127.0.0.1:9',
  env = win
    ? {
        SystemRoot: process.env.SystemRoot,
        SystemDrive: process.env.SystemDrive,
        ComSpec: process.env.ComSpec,
        PATHEXT: process.env.PATHEXT,
        PATH: `${process.env.SystemRoot}\\System32;${process.env.SystemRoot}`,
        USERPROFILE: resolve(user),
        HOMEDRIVE: 'C:',
        HOMEPATH: resolve(user).slice(2),
        LOCALAPPDATA: resolve(user, 'AppData/Local'),
        APPDATA: resolve(user, 'AppData/Roaming'),
        TEMP: resolve(user, 'AppData/Local/Temp'),
        TMP: resolve(user, 'AppData/Local/Temp'),
      }
    : { PATH: '/usr/bin:/bin', HOME: user }
Object.assign(env, {
  HTTP_PROXY: dead,
  HTTPS_PROXY: dead,
  ALL_PROXY: dead,
  JULIA_PKG_SERVER: dead,
  NO_PROXY: '127.0.0.1,localhost',
})
const cli = (...a) => run(undefined, a)
cli.withInput = (input, ...a) => run(input, a)
function run(input, a) {
  const t = performance.now(),
    r = win
      ? spawnSync(
          'cmd.exe',
          ['/d', '/s', '/c', `""${resolve(app)}\\opendynamics.cmd" ${a.map((q) => `"${q}"`).join(' ')}"`],
          { env, input, encoding: 'utf8', windowsVerbatimArguments: true, cwd: user },
        )
      : spawnSync(`${app}/opendynamics`, a, { env, input, encoding: 'utf8', cwd: user })
  return { ...r, s: ((performance.now() - t) / 1000).toFixed(1) + ' s' }
}
let server, browser
try {
  const v = cli('version')
  check(
    'command line starts',
    v.status === 0 && /OpenDynamics 0\./.test(v.stdout),
    v.s + ' ' + v.stderr.slice(0, 300),
  )
  const labs = resolve(app, 'depot/dev/OpenDynamics/examples/labs')
  const h = cli('run', `${labs}/lab1-solution.od.json`, '--csv', `${resolve(user)}/lab1 é.csv`)
  check('lab 1 runs headlessly', h.status === 0, h.s + ' ' + h.stderr.slice(0, 300))
  const vf = cli('verify', resolve(app, 'depot/dev/OpenDynamics/examples/control/motor-speed.od.json'))
  check(
    'an example passes its own checks',
    vf.status === 0 && /^passed/.test(vf.stdout),
    vf.s + ' ' + vf.stderr.slice(0, 200),
  )
  // the limits of a value, and a fit to the file that lab 1 has just written: the plant of that lab has a time constant of 1 s
  const lim = cli(
      'limits',
      resolve(app, 'depot/dev/OpenDynamics/examples/control/motor-speed.od.json'),
      '--over',
      'load.final=0,2',
      '--json',
    ),
    most = lim.status === 0 ? JSON.parse(lim.stdout).result.parts[0].to : NaN
  check(
    'the largest load of an example is found',
    Math.abs(most - 0.0843) < 0.0005,
    `${most} N m, ${lim.s} ${lim.stderr.slice(0, 200)}`,
  )
  const fit = cli(
      'fit',
      `${labs}/lab1-solution.od.json`,
      `${resolve(user)}/lab1 é.csv`,
      '--range',
      'plant.tau=0.2,5',
      '--set',
      'plant.tau=3',
      '--json',
    ),
    tau = fit.status === 0 ? JSON.parse(fit.stdout).result.set['plant.tau'] : NaN
  check(
    'a model is fitted to a recorded file',
    Math.abs(tau - 1) < 1e-6,
    `τ = ${tau} s, ${fit.s} ${fit.stderr.slice(0, 200)}`,
  )
  const mcp = cli.withInput(
    [
      JSON.stringify({
        jsonrpc: '2.0',
        id: 1,
        method: 'initialize',
        params: { protocolVersion: '2025-11-25', capabilities: {}, clientInfo: { name: 't', version: '1' } },
      }),
      JSON.stringify({ jsonrpc: '2.0', id: 2, method: 'tools/list' }),
    ].join('\n') + '\n',
    'mcp',
    '--workspace',
    resolve(user),
  )
  const lines = mcp.stdout
    .trim()
    .split('\n')
    .map((q) => {
      try {
        return JSON.parse(q)
      } catch {
        return null
      }
    })
  check(
    'the agent server answers with nothing else on its output',
    lines.length === 2 && lines.every(Boolean) && lines.find((q) => q.id === 2).result.tools.length > 10,
    mcp.s,
  )
  check(
    'nothing was compiled again',
    !/recompil/i.test(h.stderr) && !existsSync(`${user}/AppData/Local/OpenDynamics/depot/compiled`),
    '',
  )
  const t0 = performance.now(),
    port = 8900
  server = win
    ? spawn(
        'cmd.exe',
        ['/d', '/s', '/c', `""${resolve(app)}\\opendynamics.cmd" studio --port ${port} --no-browser"`],
        {
          env: { ...env, OPENDYNAMICS_TOKEN: 'testtoken' },
          windowsVerbatimArguments: true,
          cwd: user,
          stdio: 'ignore',
        },
      )
    : spawn(`${app}/opendynamics`, ['studio', '--port', String(port), '--no-browser'], {
        env: { ...env, OPENDYNAMICS_TOKEN: 'testtoken' },
        stdio: 'ignore',
      })
  browser = await chromium.launch({ channel: 'chrome' })
  const page = await (await browser.newContext({ viewport: { width: 1440, height: 900 } })).newPage(),
    outside = []
  page.on('request', (r) => {
    if (!/^(http|ws):\/\/127\.0\.0\.1:|^(data|blob):/.test(r.url())) outside.push(r.url())
  })
  for (;;) {
    try {
      await page.goto(`http://127.0.0.1:${port}/#token=testtoken`)
      break
    } catch {
      if (performance.now() - t0 > 60000) throw new Error('the server did not start')
      await new Promise((r) => setTimeout(r, 50))
    }
  }
  await page.waitForFunction(
    () => window.studio?.state().catalog.length > 20 && document.querySelector('[data-testid=canvas]'),
  )
  check('editor opens', true, ((performance.now() - t0) / 1000).toFixed(1) + ' s')
  const st = (e) => page.evaluate(`(() => { const s = window.studio.state(); return ${e} })()`)
  const open = async (f) => {
    await page.getByRole('button', { name: 'File', exact: true }).click()
    await page.getByText('Examples…', { exact: true }).click()
    await page.getByTestId(`file-${f}.od.json`).click()
    await page.waitForFunction(() => {
      const s = window.studio.state()
      return s.dialog === null && Object.keys(s.doc.blocks).length > 0 && s.checkedRevision === s.revision
    })
  }
  const run = async () => {
    const b = await st('s.current')
    await page.getByTestId('run').click()
    await page.waitForFunction(
      (q) => {
        const s = window.studio.state()
        return !s.running && s.current !== q
      },
      b,
      { timeout: 90000 },
    )
    return st('s.runs.find((r) => r.runId === s.current)')
  }
  const last = async (sig) => {
    const id = await st('s.current')
    const t = await page.evaluate(
      ([i, s]) => window.studio.call('trace', { runId: i, signals: [s] }),
      [id, sig],
    )
    return t.v[0].at(-1)
  }
  await open('labs/lab1-solution')
  let r = await run()
  check('first result on screen', r.status === 'success', ((performance.now() - t0) / 1000).toFixed(1) + ' s')
  check(
    'lab 1 final value 2/3',
    Math.abs((await last('plant.y')) - (2 / 3) * (1 - Math.exp(-15))) < 1e-6,
    await last('plant.y'),
  )
  const csv = readFileSync(`${user}/lab1 é.csv`, 'utf8')
      .trim()
      .split('\n')
      .filter((q) => !q.startsWith('#')),
    col = csv[0].split(',').findIndex((q) => /plant\.y/.test(q))
  check(
    'headless result equals the editor',
    Math.abs(Number(csv.at(-1).split(',')[col]) - (await last('plant.y'))) <= 1e-8,
    csv.at(-1).split(',')[col],
  )
  await page.getByTestId('block-gain').click()
  await page.getByTestId('param-K').fill('4')
  await page.getByTestId('param-K').press('Enter')
  r = await run()
  check(
    'gain 4 without a rebuild',
    r.meta.structuralCacheHit && Math.abs((await last('plant.y')) - 0.8) < 1e-6,
    await last('plant.y'),
  )
  await page.keyboard.press('Control+s')
  await page.getByTestId('save-name').fill('mi práctica 1')
  await page.getByTestId('save-ok').click()
  await page.waitForFunction(() => window.studio.state().file?.source === 'home')
  const saved = `${user}/OpenDynamics/mi práctica 1.od.json`
  check('saved in the user folder', existsSync(saved), saved)
  const again = cli('run', resolve(saved))
  check('saved model runs headlessly', again.status === 0, again.s)
  await open('labs/lab2-solution')
  r = await run()
  const e = await page.evaluate((id) => window.studio.call('report', { runId: id }), r.runId)
  check(
    'lab 2 battery peak 20.12 A',
    r.status === 'success' && Math.abs(e.values['bat.ipk'] - 20.117) < 0.01,
    e.values['bat.ipk'],
  )
  check('lab 2 energy balance', Math.abs(r.ledger.relativeResidual) < 1e-6, r.ledger.relativeResidual)
  const had = readdirSync(`${user}/OpenDynamics`)
  await page.getByRole('button', { name: 'File', exact: true }).click()
  await page.getByText('Export project bundle', { exact: true }).click()
  let made
  for (
    let k = 0;
    k < 100 && !(made = readdirSync(`${user}/OpenDynamics`).find((q) => !had.includes(q) && !/tmp/.test(q)));
    k++
  )
    await new Promise((r) => setTimeout(r, 100))
  await new Promise((r) => setTimeout(r, 500))
  const un = cli('unbundle', resolve(`${user}/OpenDynamics/${made}`), resolve(`${user}/unpacked`))
  check('bundle exports and unpacks', made && un.status === 0, `${made} ${un.stderr.slice(0, 200)}`)
  const re =
    un.status === 0
      ? cli(
          'check',
          resolve(
            `${user}/unpacked`,
            readdirSync(`${user}/unpacked`, { recursive: true }).find((q) => q.endsWith('.od.json')),
          ),
        )
      : { status: 9 }
  check('unpacked model is ready to run', re.status === 0, re.stdout?.trim())
  await open('microgrid/one-day-dispatch')
  r = await run()
  check(
    'optimiser works offline',
    r.status === 'success' && r.meta.solves.failed === 0,
    JSON.stringify(r.meta.solves).slice(0, 80),
  )
  await page.evaluate(() => {
    window.studio.state().set?.({})
  })
  check('no request left the computer', !outside.length, outside.slice(0, 3))
  await page.screenshot({ path: '../build/evidence/package.png' })
} catch (e) {
  check('finished without an exception', false, e.stack)
} finally {
  await browser?.close()
  if (server) win ? spawnSync('taskkill', ['/pid', String(server.pid), '/t', '/f']) : server.kill()
  await new Promise((r) => setTimeout(r, 1500))
  renameSync(app, from)
}
mkdirSync('../build/evidence', { recursive: true })
writeFileSync('../build/evidence/package.json', JSON.stringify(results, null, 1))
process.exit(results.every((q) => q.pass) ? 0 : 1)
