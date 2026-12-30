// Writes public/licenses.txt: the licences of everything that ends up in the built editor.
import { readFileSync, readdirSync, writeFileSync } from 'node:fs'
const { packages } = JSON.parse(readFileSync('package-lock.json', 'utf8'))
// Published without its licence text; it comes from the React repository and is under the same licence.
const same = { 'node_modules/react-compiler-runtime': 'node_modules/react' }
const bundled = ([dir, p]) => dir && !p.dev && !p.devOptional && !p.optional && !dir.includes('@types/')
const parts = Object.entries(packages)
  .filter(bundled)
  .map(([dir, p]) => {
    const from = same[dir] ?? dir,
      file = readdirSync(from).find((f) => /^(licen[sc]e|copying)/i.test(f))
    if (!file) throw new Error(`${dir} has no licence file`)
    const title = `${dir.replace(/^.*node_modules\//, '')} ${p.version} (${p.license})`
    return `${title}\n${'='.repeat(title.length)}\n\n${readFileSync(`${from}/${file}`, 'utf8').replace(/\r\n/g, '\n').trim()}\n`
  })
writeFileSync(
  'public/licenses.txt',
  `OpenDynamics Studio is MIT licensed. Its built editor contains the following software and fonts.\n\n${parts.join('\n\n')}`,
)
console.log(`${parts.length} licences`)
