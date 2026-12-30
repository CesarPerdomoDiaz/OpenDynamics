// One picture of all pictures in a folder.   node test/sheet.mjs <folder> <columns>
import { chromium } from '@playwright/test'
import { readdirSync, readFileSync } from 'node:fs'
const [dir, cols] = process.argv.slice(2),
  fs = readdirSync(dir).filter((f) => f.endsWith('.png') && !f.startsWith('_'))
const b = await chromium.launch({ channel: 'chrome' }),
  p = await b.newPage({ viewport: { width: 1900, height: 800 } })
await p.setContent(
  `<style>body{margin:0;display:grid;grid-template-columns:repeat(${cols},1fr);gap:6px;font:12px sans-serif}img{width:100%;border:1px solid #999}</style>` +
    fs
      .map(
        (f) =>
          `<div>${f}<img src="data:image/png;base64,${readFileSync(`${dir}/${f}`).toString('base64')}"></div>`,
      )
      .join(''),
)
await p.screenshot({ path: `${dir}/_sheet.png`, fullPage: true })
await b.close()
