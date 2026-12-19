// Additional real-game poses for cabinHands.test.mjs. CONTACT_REVIEW saves
// the rendered WebGL buffer and counts all passes, including the mirrors.
import assert from 'node:assert/strict'
import { mkdirSync, writeFileSync } from 'node:fs'

const out = process.env.CONTACT_REVIEW
const run = (page, code) => page.evaluate((c) => window.labEval(c), code)
async function capture(page, name, pose = '') {
  if (!out) return
  mkdirSync(out, { recursive: true })
  const { image, ...cost } = await run(page, `(() => {
    ${pose}
    window.labDraw = true
    renderer.info.autoReset = false
    renderer.info.reset()
    const image = renderView().toDataURL('image/webp', 0.94)
    const { calls, triangles } = renderer.info.render
    renderer.info.autoReset = true
    window.labDraw = false
    return { image, calls, triangles }
  })()`)
  console.log(name, cost)
  writeFileSync(`${out}/${name}.webp`, Buffer.from(image.split(',')[1], 'base64'))
}

export async function lookAround(page, who) {
  // The cap is the point where the driver's first-person head collapses.
  // Looking down at the wheel should still show both arms. Sweep the full
  // turn, including the path to the gap between the headrests.
  const result = await run(page, `(() => {
    const cap = inside.root.getObjectByName('Bip01_Head')
    const project = bone => bone.getWorldPosition(new T.Vector3()).project(camera)
    const visible = p => Math.max(Math.abs(p.x), Math.abs(p.y), Math.abs(p.z)) < 1
    const seen = []
    pitchView = -0.35
    for (let i = -180; i <= 180; i += 3) {
      orbit = i * Math.PI / 180
      window.labStep()
      camera.updateMatrixWorld()
      if (visible(project(cap))) seen.push(i)
    }
    orbit = 0
    pitchView = -0.62
    window.labStep()
    camera.updateMatrixWorld()
    const wrists = ['L','R'].map(s => visible(project(inside.root.getObjectByName('Bip01_'+s+'_Hand'))))
    return { seen, wrists }
  })()`)
  console.log(who, 'rear sweep', result)
  if (out) {
    for (const [name, yaw, pitch] of [['shoulder', 2.42, -0.35], ['rear', Math.PI, 0], ['down', 0, -0.62]]) {
      await run(page, `orbit=${yaw};pitchView=${pitch};window.labStep(2)`)
      await capture(page, who + '-' + name)
    }
  }
  await run(page, 'orbit=pitchView=0;view=0;window.labStep(2)')
  const outside = await run(page, 'inside.figure.probe()')
  assert(outside.head === 1 && outside.hair, 'full driver returns in exterior view')
  await run(page, 'view=3;window.labStep(2)')
  assert.deepEqual(result, { seen: [], wrists: [true, true] })
}

export async function counterOrder(page) {
  await run(page, `
    trip.graphics = 1; trip.density = 0
    Object.assign(p, placed(labClerk.venue, 6.45, 0), { angle: labClerk.venue.yaw - Math.PI/2 })
    gait.stop(); facing = p.angle
    window.labStep(8)`)
  await page.waitForFunction(() => window.labClerk.worn())
  const snapshot = '([pack.cash, pack.meal, pack.coffee])'
  const before = await run(page, snapshot)
  const total = await run(page, `(() => {
    const rows = ['basic', 'cold-brew'].map(id => labClerk.venue.menu.find(r => r.id === id))
    store.serve(rows, 0, labClerk.venue)
    return rows[0].price + rows[1].price
  })()`)
  for (const item of ['meal', 'coffee']) {
    assert.equal(await run(page, 'store.action?.prop'), item)
    const sample = async (frames) => page.evaluate(async (frames) => {
      const { holdOf, reading } = await import('/src/hold.js')
      const { labClerk: clerk, labStep, labEval } = window
      const prop = clerk.root.parent.getObjectByName('Pickup/' + clerk.venue.uid + '/' + labEval('store.action.prop'))
      // 40 equal steps per item. Full hold begins at 16%, set-down at 80%.
      const ms = labEval('store.action.duration') * 1000 / 40
      let miss = 0, gap = 0
      for (let i = 0; i < frames; i++) {
        labStep(1, ms)
        const arm = clerk.worn().arms.Right
        if (!prop.visible || !clerk.root.visible || !arm.held) throw Error('incomplete counter handoff')
        // Read against the prop, independently of the solver's wrist goal.
        const actual = holdOf(prop).at.sub(clerk.root.position).applyQuaternion(clerk.root.quaternion.clone().invert())
        const r = reading(arm, { ...arm.held, at: actual })
        gap = r.off ?? Math.hypot(r.palm, r.along)
        const pct = labEval('store.action.pct')
        if (pct >= 0.16 && pct < 0.801) miss = Math.max(miss, arm.miss, gap)
      }
      return { miss, gap, position: prop.position.toArray() }
    }, frames)
    const down = await sample(32)
    const pose = `
      const point = (...v) => labClerk.root.localToWorld(new T.Vector3(...v))
      camera.position.copy(point(0.54, 1.42, 1.48))
      camera.lookAt(point(-0.19, 1.23, 0.47))
      camera.fov = 33; camera.updateProjectionMatrix(); camera.updateMatrixWorld()`
    await capture(page, item + '-down', pose)
    const away = await sample(4)
    await capture(page, item + '-away', pose)
    console.log(item, 'carrying miss', down.miss, 'released gap', away.gap)
    assert(down.miss < 0.012 && down.gap < 0.012 && away.gap > 0.08, 'carry to contact, then let go')
    assert.deepEqual(away.position, down.position, 'withdraw without dragging the order')
    assert.deepEqual(await run(page, snapshot), before, 'no debit or delivery before the entire ticket completes')
    await run(page, `for(let i=0; i<8 && store.action?.prop==='${item}'; i++) window.labStep(1, 80)`)
  }
  await run(page, 'window.labStep(4)')
  assert.deepEqual(await run(page, snapshot), [before[0] - total, before[1] + 1, before[2] + 1])
  assert.equal(await run(page, '!!store.action || !!labClerk.worn().arms.Right.held'), false)
  for (const item of ['meal', 'coffee'])
    assert.equal(await run(page, `area.group.getObjectByName('Pickup/' + labClerk.venue.uid + '/${item}').visible`), false)
}
