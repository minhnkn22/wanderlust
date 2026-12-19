// The first character screen must never draw the generated body under, or
// before, a ready-made avatar: slow downloads, fast switching, failed loads.
import assert from 'node:assert/strict'
import { chromium } from 'playwright'
import { createServer } from 'vite'
const server = await createServer({
  server: { hmr: false, port: 5081, host: '127.0.0.1' },
  logLevel: 'error',
})
await server.listen()
const b = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH || undefined,
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
// Drawn meshes of the creator's figure: the generated body's, and avatars on it.
const state = (p) =>
  p.evaluate(() => {
    const { root, skin, bones } = window.creatorFigure()
    let body = 0
    const count = (o) => {
      if (!o.visible) return
      if (o.isMesh && o.material.visible && o.layers.mask) body++
      for (const c of o.children) if (!c.isBone) count(c)
    }
    count(skin)
    for (const c of bones.Head.children) if (!c.isBone) count(c)
    const avatars = root.children.filter((o) => o.getObjectByName('Bip01')).length
    return { body, avatars }
  })
async function open(files) {
  const p = await b.newPage({ viewport: { width: 1300, height: 810 } })
  p.setDefaultTimeout(25000)
  await p.route('**/src/studio.js*', async (r) => {
    const response = await r.fetch()
    await r.fulfill({
      response,
      body: (await response.text()).replace(
        'actor.pose(1, 0, 0)',
        'window.creatorFigure=()=>actor;actor.pose(1,0,0)',
      ),
    })
  })
  await p.route(/rocketbox\/[^/]+\.glb(\?|$)/, files)
  await p.goto(server.resolvedUrls.local[0], { waitUntil: 'commit' })
  await p.waitForFunction(() => !!window.creatorFigure?.())
  return p
}
const shot = async (p, name) => {
  await p.waitForTimeout(500)
  if (process.env.REVIEW)
    await p.screenshot({ path: process.env.REVIEW + '/' + name + '.png' })
}
const failures = []
// Check the actual model on screen, even when a late download has just
// resolved. The selected wearer's own mouth must still guide the cup.
async function sip(page, key) {
  const got = await page.evaluate(() => {
    const rig = window.creatorFigure()
    const model = rig.root.children.find((o) => o.getObjectByName('Bip01'))
    const action = { kind: 'coffee', prop: 'coffee', pct: 0.52, initial: 2 }
    for (let i = 0; i < 3; i++) rig.pose(2, 0, 0, 0, action)
    const cup = rig.held.coffee
    const point = () => cup.position.clone()
    const lip = (name) => rig.root.worldToLocal(model.getObjectByName('Bip01_M' + name + 'Lip').getWorldPosition(point()))
    const mouth = lip('Upper').lerp(lip('Bottom'), 0.5)
    const { rim, lip: edge } = cup.userData.hold
    const gap = mouth.distanceTo(point().set(0, rim, -edge).applyQuaternion(cup.quaternion).add(cup.position))
    rig.pose(1, 0, 0)
    return { active: rig.worn()?.key, attached: rig.worn()?.model === model, gap }
  })
  console.log('sip', key, got)
  if (got.active !== key || !got.attached || !(got.gap < 0.03))
    failures.push('sip ' + key + ' ' + JSON.stringify(got))
}
const expect = async (p, name, want) => {
  await shot(p, name)
  const got = await state(p)
  console.log(name, got)
  try {
    if (want.body) assert.ok(got.body > 0)
    else assert.equal(got.body, 0)
    assert.equal(got.avatars, want.avatars)
  } catch {
    failures.push(name + ' ' + JSON.stringify({ got, want }))
  }
}
try {
  // Hold every avatar file, then let chosen ones through.
  const gates = new Map()
  const gate = (key) => {
    if (!gates.has(key)) {
      let pass
      const wait = new Promise((r) => (pass = r))
      gates.set(key, { wait, pass })
    }
    return gates.get(key)
  }
  const p = await open(async (r) => {
    await gate(/([^/]+)\.glb/.exec(r.request().url())[1]).wait
    await r.continue().catch(() => {})
  })
  const release = async (key) => {
    gate(key).pass()
    await p.waitForTimeout(1500)
  }
  await expect(p, 'loading', { body: false, avatars: 0 })
  // Change choice before the first one arrives; the late one must not undo it.
  await p.click('[data-character=pm]')
  await p.waitForTimeout(300)
  await release('m07')
  await expect(p, 'second-first', { body: false, avatars: 1 })
  await release('f03')
  await expect(p, 'late-first', { body: false, avatars: 1 })
  await sip(p, 'pm')
  const retired = await p.evaluateHandle(() => {
    const bones = []
    window.creatorFigure().worn().model.traverse((o) => {
      if (o.isSkinnedMesh && o.skeleton.boneTexture) bones.push(o.skeleton)
    })
    return bones
  })
  // The worn avatar stays until the next is ready.
  await p.click('[data-character=m05]')
  await expect(p, 'switching', { body: false, avatars: 1 })
  await release('m05')
  await expect(p, 'switched', { body: false, avatars: 1 })
  await sip(p, 'm05')
  assert(await retired.evaluate((bones) => bones.length && bones.every((s) => !s.boneTexture)),
    'the previous avatar releases its bone textures')
  await retired.dispose()
  await p.click('[data-character=classic]')
  await expect(p, 'custom', { body: true, avatars: 0 })
  // An avatar that arrives after the custom figure was chosen stays away.
  await p.click('[data-character=m08]')
  await p.waitForTimeout(300)
  await p.click('[data-character=classic]')
  await release('m08')
  await expect(p, 'custom-kept', { body: true, avatars: 0 })
  if (await p.evaluate(() => !!window.creatorFigure().worn())) failures.push('Custom still has a wearer')
  await p.click('[data-character=pf]')
  await p.waitForTimeout(1500)
  await expect(p, 'back', { body: false, avatars: 1 })
  // Picking a packet while carrying a cup changes grip without an empty frame.
  const packet = await p.evaluate(async () => {
    const { reading } = await import('/src/hold.js')
    const rig = window.creatorFigure()
    rig.pose(2, 0, 0, 0, null, 'coffee')
    const arm = rig.worn().arms.Right
    for (let i = 1; i <= 60; i++)
      rig.pose(2 + i / 60, 0, 0, 0, null, 'food', false, 0, 0, 0, 1 / 60)
    return { rotation: arm.hand.quaternion.length(), gap: reading(arm, arm.held).off }
  })
  console.log('cup to packet', packet)
  assert(Math.abs(packet.rotation - 1) < 1e-5 && packet.gap < 0.012)
  await p.close()
  // Without the avatar there must still be someone on screen.
  const q = await open((r) => r.abort())
  await q.waitForTimeout(1500)
  await expect(q, 'failed', { body: true, avatars: 0 })
  if (failures.length) throw Error(failures.join('\n'))
  console.log('First look passed')
} finally {
  await b.close()
  await server.close()
}
