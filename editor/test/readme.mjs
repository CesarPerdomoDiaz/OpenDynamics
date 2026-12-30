// The pictures of the README, taken from the running program.
//   node test/readme.mjs <address with #token=…> <output folder>
// Writes banner.png, blocks.png, one picture per toolbox and the frames of the animation (frames/NN-<ms>.png), which any
// program that makes GIFs can join: the number after the dash is how long a frame stays, in milliseconds.
import { chromium } from '@playwright/test'
import { mkdirSync, readFileSync, rmSync } from 'node:fs'
const [url, out] = process.argv.slice(2)
rmSync(`${out}/frames`, { recursive: true, force: true })
mkdirSync(`${out}/frames`, { recursive: true })
const b = await chromium.launch({ channel: 'chrome' })
const start = async (width, height, scale = 1) => {
  const page = await b.newPage({
    viewport: { width, height },
    deviceScaleFactor: scale,
    colorScheme: 'light',
  })
  page.setDefaultTimeout(15000)
  page.on('pageerror', (e) => console.log('page error:', e.message))
  await page.goto(url)
  await page.waitForFunction(() => window.studio?.state().engine === 'ready', null, { timeout: 60000 })
  return page
}
const open = async (page, f) => {
  await page.evaluate(async (p) => {
    await window.studio.state().open({ path: p, source: 'example' })
  }, f + '.od.json')
  await page.waitForTimeout(600)
}
const run = async (page) => {
  await page.getByTestId('run').click()
  await page.waitForFunction(
    () => !window.studio.state().running && window.studio.state().runs.length,
    null,
    { timeout: 60000 },
  )
  await page
    .getByText('Loading traces')
    .waitFor({ state: 'hidden', timeout: 60000 })
    .catch(() => {})
  await page.waitForTimeout(500)
}
const scope = (page, name) =>
  page
    .getByRole('tab', { name, exact: true })
    .or(page.getByRole('button', { name, exact: true }))
    .last()
    .click()

async function toolboxes() {
  const page = await start(1040, 800, 1.5)
  // without the library and the settings, so that the diagram and its result are large enough to read
  await page.addStyleTag({
    content:
      '.side, .inspector, .ribbon { display: none !important } :has(> .inspector) { grid-template-columns: 0 minmax(0, 1fr) 0 !important }',
  })
  for (const [file, f, s] of [
    ['control', 'control/motor-speed', 'Speed'],
    ['drives', 'vehicle/traction-motor', 'Speed of the car'],
    ['microgrid', 'microgrid/island-day', 'Power'],
    ['pulsed-drive', 'electrical/pulsed-drive', 'Currents of the phases'],
    ['exciter', 'electrical/exciter-and-stabiliser', 'Speed deviation'],
  ]) {
    await open(page, f)
    await page.evaluate(() => window.studio.state().run?.())
    await page.waitForFunction(
      () => !window.studio.state().running && window.studio.state().runs.length,
      null,
      { timeout: 60000 },
    )
    await page.waitForTimeout(500)
    await page.locator('.react-flow__controls-fitview').click()
    await scope(page, s)
    await page.waitForTimeout(500)
    const c = await page.getByTestId('canvas').boundingBox()
    await page.screenshot({
      path: `${out}/${file}.png`,
      clip: { x: c.x, y: c.y, width: c.width, height: 776 - c.y },
    })
  }
  await page.close()
}
async function animation() {
  const page = await start(1280, 800)
  let n = 0
  const say = (t) =>
    page.evaluate((t) => {
      const d =
        document.getElementById('say') ??
        document.body.appendChild(Object.assign(document.createElement('div'), { id: 'say' }))
      d.style.cssText =
        'position:fixed;left:50%;top:106px;transform:translateX(-50%);background:#0f3d44;color:#fff;font:600 19px "IBM Plex Sans Variable",sans-serif;padding:8px 22px;border-radius:24px;z-index:9999;box-shadow:0 4px 18px #0005;white-space:nowrap'
      d.textContent = t
    }, t)
  const shot = async (ms) => {
    await page.waitForTimeout(250)
    await page.screenshot({ path: `${out}/frames/${String(n++).padStart(2, '0')}-${ms}.png` })
  }
  await open(page, 'vehicle/electric-car')
  await say('Draw the system: battery, motor, gear and car')
  await shot(2600)
  await page.evaluate(() => window.studio.state().select(['car']))
  await say('Set the data of each part')
  await shot(2400)
  await page.evaluate(() => window.studio.state().select([]))
  await run(page)
  await scope(page, 'Speed')
  await say('Run it: the car follows the urban cycle')
  await shot(3000)
  await scope(page, 'Battery level')
  await say('Braking charges the battery again')
  await shot(2600)
  await page.getByTestId('tab-checks').click()
  await say('State what it must do …')
  await shot(2200)
  await page.getByTestId('verify').click()
  await page.getByTestId('verdict').waitFor({ timeout: 60000 })
  await page.waitForTimeout(600)
  await say('… and have it checked')
  await shot(3600)
  await page.close()
}
const groups = [
  [
    'Control Systems',
    '#2b3f43',
    [
      'Sources',
      'Math',
      'Continuous',
      'Discrete',
      'Nonlinear',
      'Logic',
      'Controllers',
      'Plants',
      'Displays',
      'Structure',
    ],
  ],
  [
    'Machines, Drives & Electric Vehicles',
    '#1f6fb5',
    ['Machines', 'Three-Phase', 'Drives', 'Vehicle', 'Rotation'],
  ],
  ['Microgrids & Energy Management', '#a35a00', ['Microgrid', 'Power devices', 'Storage']],
  ['Circuits', '#12767f', ['Electrical']],
]
async function gallery() {
  const page = await start(1440, 900, 1.5)
  while (await page.locator('.palette-list .group[aria-expanded=false]').count())
    await page.locator('.palette-list .group[aria-expanded=false]').first().click()
  const n = await page.evaluate((groups) => {
    const found = new Map(
      [...document.querySelectorAll('.palette-list section')].map((s) => [
        s.querySelector('.group').textContent.trim(),
        s.querySelector('.items'),
      ]),
    )
    const box = document.createElement('div')
    box.id = 'gallery'
    for (const [title, colour, names] of groups) {
      const h = document.createElement('div')
      h.textContent = title
      h.style.cssText = `color:#fff;background:${colour};margin:18px 0 6px;padding:7px 14px;border-radius:6px;font-size:19px;font-weight:600`
      box.append(h)
      const row = document.createElement('div')
      row.style.cssText = 'display:flex;flex-wrap:wrap;gap:4px 22px'
      for (const name of names) {
        const items = found.get(name)
        if (!items) continue
        found.delete(name)
        const s = document.createElement('div'),
          t = document.createElement('div'),
          c = items.cloneNode(true)
        t.textContent = name
        t.style.cssText = 'font-weight:600;font-size:13px;color:#56696c;margin:4px 0 2px 6px'
        c.style.cssText = 'display:flex;flex-wrap:wrap;gap:3px'
        for (const i of c.children) i.style.width = '82px'
        s.append(t, c)
        row.append(s)
      }
      box.append(row)
    }
    box.style.cssText =
      'position:absolute;inset:0 0 auto 0;z-index:9999;background:#fff;padding:2px 22px 24px;box-shadow:0 0 0 40px #fff'
    document.documentElement.style.cssText = document.body.style.cssText = 'height:auto;overflow:visible'
    document.body.append(box)
    return { shown: box.querySelectorAll('.item').length, left: [...found.keys()] }
  }, groups)
  await page.addStyleTag({
    content: '#gallery .item { background: none !important; border-color: transparent !important }',
  })
  await page.mouse.move(0, 0)
  console.log('gallery', JSON.stringify(n))
  const box = await page.locator('#gallery').boundingBox()
  await page.setViewportSize({ width: 1440, height: Math.ceil(box.height) })
  await page.screenshot({ path: `${out}/blocks.png` })
  // the banner uses five of the same symbols
  const art = await page.evaluate(() =>
    Object.fromEntries(
      ['shaft.wind_turbine', 'shaft.gear', 'machine.induction', 'ac.transformer', 'ac.grid'].map((t) => [
        t,
        document.querySelector(`#gallery [data-type="${t}"] svg.sym`)?.outerHTML,
      ]),
    ),
  )
  await page.close()
  const logo = readFileSync('public/icon.svg', 'utf8')
  const p = await b.newPage({ viewport: { width: 1280, height: 340 }, deviceScaleFactor: 2 })
  const tile = (t, c) => `<div class="t" style="color:${c}">${art[t]}</div>`,
    wire = (c) => `<i style="background:${c}"></i>`
  await p.goto(url.replace(/#.*/, ''))
  await p.waitForTimeout(500)
  await p.evaluate(
    (html) => {
      document.body.innerHTML = html
    },
    `<style>
    body{margin:0;width:1280px;height:340px;background:#0f3d44;color:#fff;font-family:"IBM Plex Sans Variable",sans-serif;overflow:hidden;display:block}
    .b{position:absolute;inset:0;background:radial-gradient(#ffffff17 1.2px,transparent 1.3px) 0 0/22px 22px;padding:34px 60px;box-sizing:border-box}
    .h{display:flex;align-items:center;gap:22px} .h svg{width:84px;height:84px;outline:2px solid #ffffff30;border-radius:19px} h1{margin:0;font-size:60px;font-weight:650;letter-spacing:-1px} h1 span{font-weight:350}
    p{margin:14px 0 0;font-size:28px;color:#cfe3e2} .r{display:flex;align-items:center;margin-top:28px} .t{width:92px;height:80px;background:#fff;border-radius:7px;display:grid;place-items:center}
    .t svg{width:58px;height:58px;fill:none;stroke:currentColor;stroke-width:1.6;stroke-linecap:round;stroke-linejoin:round} .t .solid{fill:currentColor;stroke:none} .t .heavy{stroke-width:4} .t .faint{opacity:.45}
    .r i{height:4px;width:56px} .k{margin-left:44px;font-size:20px;line-height:1.5;color:#f4b740;font-weight:600}</style>
    <div class="b"><div class="h">${logo}<h1>OpenDynamics <span>Studio</span></h1></div><p>Draw machines, drives, microgrids and control systems. Run them. Check them.</p>
    <div class="r">${tile('shaft.wind_turbine', '#1c8a4d')}${wire('#4fc487')}${tile('shaft.gear', '#1c8a4d')}${wire('#4fc487')}${tile('machine.induction', '#1f6fb5')}${wire('#6fb4ee')}${tile('ac.transformer', '#1f6fb5')}${wire('#6fb4ee')}${tile('ac.grid', '#1f6fb5')}
    <div class="k">Block diagrams, solved in Julia<br>Free, open source, works offline</div></div></div>`,
  )
  await p.evaluate(() => document.fonts.ready)
  await p.waitForTimeout(400)
  await p.screenshot({ path: `${out}/banner.png` })
  await p.close()
}
try {
  await Promise.all([toolboxes(), gallery()])
  await animation()
} finally {
  await b.close()
}
