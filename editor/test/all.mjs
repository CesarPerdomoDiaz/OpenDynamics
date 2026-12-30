// Runs the browser tests at the same time, each file with its own server, port and home folder.
//   node test/all.mjs [name ...]
import { spawn } from 'node:child_process'
import { mkdirSync, readdirSync, writeFileSync } from 'node:fs'
const want = process.argv.slice(2)
const parts = readdirSync('test')
  .filter((f) => f.endsWith('.spec.ts'))
  .map((f) => f.slice(0, -8))
  .filter((f) => !want.length || want.includes(f))
mkdirSync('../build/evidence', { recursive: true })
let failed = 0,
  next = 0
const one = (part, port) =>
  new Promise((done) => {
    let log = ''
    const p = spawn(process.execPath, ['node_modules/@playwright/test/cli.js', 'test', `${part}.spec.ts`], {
      env: { ...process.env, OD_PART: part, OD_PORT: String(port) },
    })
    p.stdout.on('data', (d) => (log += d))
    p.stderr.on('data', (d) => (log += d))
    p.on('close', (code) => {
      failed += code ? 1 : 0
      writeFileSync(`../build/evidence/${part}.log`, log)
      console.log(
        `===== ${part}: ${code ? 'FAILED' : 'passed'}\n${log
          .split('\n')
          .filter((l) => !l.startsWith('[WebServer]'))
          .join('\n')
          .trim()}`,
      )
      done()
    })
  })
const lane = async () => {
  while (next < parts.length) {
    const i = next++
    await one(parts[i], 8571 + i)
  }
}
await Promise.all([lane(), lane(), lane()]) // three Julia engines at most: about 1 GB each
process.exit(failed ? 1 : 0)
