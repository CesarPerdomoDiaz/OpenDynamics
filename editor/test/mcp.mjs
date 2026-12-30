// The MCP server as a real process, driven by the official client library rather than by our own reading of the protocol.
//   node test/mcp.mjs
import { Client } from '@modelcontextprotocol/sdk/client/index.js'
import { StdioClientTransport } from '@modelcontextprotocol/sdk/client/stdio.js'
import { mkdirSync, rmSync, writeFileSync } from 'node:fs'
import { resolve } from 'node:path'
const ws = resolve('../build/mcp-workspace')
rmSync(ws, { recursive: true, force: true })
mkdirSync(ws, { recursive: true })
const results = [],
  check = (name, pass, detail = '') => {
    results.push({ name, pass: !!pass, detail: String(detail) })
    console.log(pass ? 'pass ' : 'FAIL ', name, detail)
  }
const t0 = performance.now(),
  el = () => ((performance.now() - t0) / 1000).toFixed(1) + ' s'
const transport = new StdioClientTransport({
  command: 'julia',
  args: [
    '--startup-file=no',
    '--threads=4',
    '--project=server',
    '../bin/opendynamics.jl',
    'mcp',
    '--workspace',
    ws,
  ],
  stderr: 'ignore',
  env: { ...process.env },
})
const client = new Client({ name: 'opendynamics-test', version: '1.0.0' })
try {
  await client.connect(transport)
  check('the official client connects', client.getServerVersion()?.name === 'opendynamics', el())
  const { tools } = await client.listTools()
  check(
    'it accepts the tool list',
    ['guide', 'edit_model', 'verify', 'propose_change'].every((n) => tools.some((t) => t.name === n)),
    tools.length + ' tools',
  )
  const call = async (name, args = {}) => {
    const r = await client.callTool({ name, arguments: args })
    return { ...r.structuredContent, error: r.isError }
  }
  const text = (await client.callTool({ name: 'guide', arguments: {} })).content[0].text
  check('it reads the guide', text.includes('find_blocks'), el())
  const built = await call(
    'edit_model',
    JSON.parse(text.slice(text.indexOf('{"model"'), text.indexOf('}]}}]}') + 6)),
  )
  check('the example of the guide builds', built.ready, el())
  const v = await call('verify', { model: 'loop' })
  check('and passes its checks', v.status === 'passed', el())
  const bad = await call('edit_model', { model: 'loop', edits: [{ op: 'set', param: 'gain.KK', value: 1 }] })
  check('a mistake comes back as advice', bad.error && /Did you mean K/.test(bad.hint), bad.hint)
  const t1 = performance.now()
  for (let i = 0; i < 50; i++) await call('verify', { model: 'loop' })
  const ms = (performance.now() - t1) / 50
  check('verifications follow each other quickly', ms < 100, ms.toFixed(1) + ' ms each')
  const many = await Promise.all(
    Array.from({ length: 20 }, (_, i) =>
      call('simulate', { model: 'loop', set: { 'gain.K': i + 1 }, signals: ['plant.y'] }),
    ),
  )
  check(
    'twenty requests at once get their own answers',
    many.every((r, i) => Math.abs(r.signals[0].end - (i + 1) / (i + 2)) < 1e-4),
    '',
  )
  const res = await client.listResources()
  check(
    'the guide is also a resource',
    res.resources.some((r) => r.uri.endsWith('/checks')),
    res.resources.length + ' topics',
  )
} catch (e) {
  check('finished without an exception', false, e.stack)
} finally {
  await client.close()
}
mkdirSync('../build/evidence', { recursive: true })
writeFileSync('../build/evidence/mcp.json', JSON.stringify(results, null, 1))
process.exit(results.every((r) => r.pass) ? 0 : 1)
