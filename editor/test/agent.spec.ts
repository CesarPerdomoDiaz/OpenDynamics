import { expect, test, type Page } from '@playwright/test'
import { Client } from '@modelcontextprotocol/sdk/client/index.js'
import { StdioClientTransport } from '@modelcontextprotocol/sdk/client/stdio.js'
import { existsSync } from 'node:fs'
import { resolve } from 'node:path'
import { example, home, setParam, start, studio } from './helpers'

// A real agent process: the official client library talking to `opendynamics mcp`.
async function agent() {
  const client = new Client({ name: 'test-agent', version: '1' })
  await client.connect(
    new StdioClientTransport({
      command: 'julia',
      args: [
        '--startup-file=no',
        '--threads=2',
        '--project=server',
        '../bin/opendynamics.jl',
        'mcp',
        '--workspace',
        resolve(home),
      ],
      stderr: 'ignore',
      env: { ...(process.env as Record<string, string>), OPENDYNAMICS_HOME: resolve(home) },
    }),
  )
  return {
    call: async (name: string, args: any = {}) => {
      const r: any = await client.callTool({ name, arguments: args })
      return { error: !!r.isError, ...r.structuredContent }
    },
    close: () => client.close(),
  }
}
const demands = {
  checks: [
    { id: 'peak', kind: 'maximum', signal: 'motor.i', limit: 9 },
    { id: 'speed', kind: 'final', signal: 'motor.w', target: 60, tolerance: 0.6 },
  ],
}
const gain = (page: Page) => studio(page, 's.doc.blocks.pi.params.Kp')

test('an invited agent proposes, the person decides, and neither overwrites the other', async ({ page }) => {
  test.setTimeout(180_000)
  await start(page)
  await example(page, 'control/motor-speed')
  await page.evaluate((c) => {
    const s = (window as any).studio.state()
    s.commit({ ...s.doc, checks: c })
  }, demands)
  const a = await agent()
  try {
    // without an invitation there is nothing to read
    expect((await a.call('read_model', { model: 'studio' })).code).toBe('no-studio')
    await page.getByRole('button', { name: 'Agent', exact: true }).click()
    await page.getByRole('menuitem', { name: 'Invite an agent' }).click()
    await expect(page.getByText('Work with an agent')).toBeVisible()
    await page.screenshot({ path: '../build/evidence/agent-invite.png' })
    await page.getByRole('button', { name: 'Close' }).click()
    await expect(page.getByTestId('invited')).toBeVisible()
    await expect.poll(async () => (await a.call('read_model', { model: 'studio' })).error).toBe(false)
    const seen = await a.call('read_model', { model: 'studio' })
    expect(seen.outline).toContain('control.dc_motor')
    expect((await a.call('verify', { model: 'studio' })).status).toBe('failed')
    expect(
      (await a.call('edit_model', { model: 'studio', edits: [{ op: 'set', param: 'pi.Kp', value: 1 }] }))
        .code,
    ).toBe('needs-review')

    // a proposal shows up with its evidence; the diagram stays as it is until the person accepts
    const p = await a.call('propose_change', {
      base_revision: seen.revision,
      intent: 'Follow the reference more gently, so that the peak current falls below 9 A.',
      author: 'Test agent',
      edits: [
        { op: 'set', param: 'pi.Kp', value: 0.1 },
        { op: 'set', param: 'pi.Ki', value: 0.35 },
        { op: 'add_block', id: 'lag', type: 'control.first_order', params: { tau: 0.8 } },
        { op: 'connect', from: 'ref.y', to: 'lag.u' },
        { op: 'connect', from: 'lag.y', to: 'pi.r', replace: true },
      ],
    })
    expect(p).toMatchObject({ error: false, status: 'open', checksFrom: "the person's model" })
    expect(p.before.status).toBe('failed')
    await page.getByTestId('review-open').click()
    await expect(page.getByTestId('intent')).toContainText('peak current')
    expect(await gain(page)).toBe(0.3)
    await expect(page.locator('.blk.mark-added')).toHaveCount(1)
    await expect(page.locator('.blk.mark-changed')).toHaveCount(1)
    await page.screenshot({ path: '../build/evidence/review.png' })
    await page.getByTestId('compare-runs').click()
    await expect.poll(() => studio(page, `s.runs.map(r => r.label).sort().join()`)).toBe('Now,Proposed')
    await page.screenshot({ path: '../build/evidence/review-compare.png' })
    await page.getByTestId('side-now').click()
    await expect(page.locator('.blk.mark-added')).toHaveCount(0)
    await page.getByTestId('accept').click()
    await expect.poll(() => gain(page)).toBe(0.1)
    expect(await studio(page, `!!s.doc.blocks.lag && s.preview === null`)).toBe(true)
    await expect.poll(() => studio(page, 's.runs.length')).toBe(0) // the comparison goes with its proposal
    expect((await a.call('proposal_status')).proposals[0].status).toBe('accepted')
    await page.keyboard.press('Control+z')
    expect(await gain(page)).toBe(0.3)
    expect(await studio(page, '!!s.doc.blocks.lag')).toBe(false) // one step back

    // the person edits something else while the agent works on an older version: both changes survive
    await expect
      .poll(async () => (await a.call('read_model', { model: 'studio' })).outline)
      .not.toContain('lag')
    const base = (await a.call('read_model', { model: 'studio' })).revision
    await setParam(page, 'ref', 'final', '50')
    const q = await a.call('propose_change', {
      base_revision: base,
      intent: 'Less gain.',
      edits: [{ op: 'set', param: 'pi.Kp', value: 0.2 }],
    })
    expect(q.error).toBe(false)
    // and then the same thing: accepting now must not overwrite the person's value
    await setParam(page, 'pi', 'Kp', '0.33')
    await page.getByTestId('review-open').click()
    await page.getByTestId('accept').click()
    await expect(page.getByText('You changed the same thing.')).toBeVisible()
    expect(await gain(page)).toBe(0.33)
    await page.getByLabel('Note to the agent').fill('Keep my gain.')
    await page.getByTestId('reject').click()
    const st = (await a.call('proposal_status')).proposals.at(-1)
    expect(st).toMatchObject({ status: 'rejected', note: 'Keep my gain.' })
    expect(await studio(page, 's.doc.blocks.ref.params.final')).toBe(50)
    // a proposal made on the old version now meets the person's value and is refused at once
    expect(
      (
        await a.call('propose_change', {
          base_revision: base,
          intent: 'Again.',
          edits: [{ op: 'set', param: 'pi.Kp', value: 0.2 }],
        })
      ).code,
    ).toBe('conflict')

    // loosening the person's own checks is called out, and judged by the original ones
    await a.call('propose_change', {
      intent: 'All checks pass now.',
      edits: [
        {
          op: 'checks',
          set: { checks: [{ id: 'peak', kind: 'maximum', signal: 'motor.i', limit: 90 }, demands.checks[1]] },
        },
      ],
    })
    await page.getByTestId('review-open').click()
    await expect(page.getByTestId('tampered')).toContainText('loosened')
    await expect(page.getByTestId('evidence')).toContainText('peak')
    await page.screenshot({ path: '../build/evidence/review-tampered.png' })
    // part of a proposal
    await page.getByRole('button', { name: 'Later' }).click()

    await page.getByRole('button', { name: 'Agent', exact: true }).click()
    await page.getByRole('menuitem', { name: 'End the invitation' }).click()
    await expect(page.getByTestId('invited')).toHaveCount(0)
    expect((await a.call('read_model', { model: 'studio' })).code).toBe('no-studio')
    expect(existsSync(`${home}/.agent-session.json`)).toBe(false)
  } finally {
    await a.close()
  }
})
