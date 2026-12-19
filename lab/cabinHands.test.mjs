// The driver's seat seen from the driver's eyes, measured in the real game
// 300 km from the world origin: the chosen character's own arms reach the
// wheel, each palm and fingertip is on the rim through a turn, a wrist stays
// near straight, a drink is held in a closed hand, nothing of the head is in
// front of the eye and skin is exact to the millimetre. Run again with the
// built body and three.js's world-space skinning, it must fail: the check
// has teeth. An avatar that cannot load must leave the built body in the
// seat. REVIEW=<dir> also saves the views. PART=pf, pm or fallback runs one
// third of it, so the three can run side by side.
import assert from 'node:assert/strict'
import { mkdirSync } from 'node:fs'
import { chromium } from 'playwright'
import { createServer } from 'vite'
import { lookAround, counterOrder } from './avatarContact.mjs'
const parts = [undefined, 'pf', 'pm', 'fallback'],
  part = process.env.PART || undefined
assert(parts.includes(part), `PART is pf, pm or fallback, not ${part}`)
const server = await createServer({
  server: { hmr: false, port: 5085 + parts.indexOf(part) * 100, host: '127.0.0.1' },
  logLevel: 'error',
})
await server.listen()
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH || undefined,
  args: ['--enable-unsafe-swiftshader', '--disable-dev-shm-usage'],
})
const review = process.env.REVIEW
if (review) mkdirSync(review, { recursive: true })
const deg = (x) => (x * 180) / Math.PI
// Degrees and metres. A hand on a rim sits a little bent back; the seat is
// close enough that an arm is hardly lengthened to reach the wheel.
const limits = { bend: 40, deviation: 25, miss: 0.012, palm: 0.012, tip: 0.02, stretch: 1.05, skin: 5, slide: 0.04 }
const errors = []
// The game with its frame loop held, so a pose is the same on every run.
// Nothing in src/play.js changes: the hooks are added to the served copy.
async function game(query, lost = false) {
  const page = await browser.newPage({ viewport: { width: 1200, height: 760 } })
  page.setDefaultTimeout(120000)
  page.on('pageerror', (e) => errors.push(e.message))
  if (query.includes('stop=bubueys'))
    await page.route('**/src/handoff.js*', async (route) => {
      const res = await route.fetch()
      await route.fulfill({
        response: res,
        body: (await res.text()).replace(
          'const items = new Map()',
          "if (venue.uid === 'sm/bubueys') window.labClerk = actor; const items = new Map()",
        ),
      })
    })
  await page.route('**/src/play.js*', async (route) => {
    const res = await route.fetch()
    await route.fulfill({
      response: res,
      body: (await res.text())
        .replace(
          'const wheelTurn = 1.28 * Math.tanh(roadAngle * 10)',
          'const wheelTurn = window.labTurn ?? 1.28 * Math.tanh(roadAngle * 10)',
        )
        .replace(
          'renderer.setAnimationLoop(frame)',
          `window.labEval=(c)=>eval(c)
           // Frames are stepped without drawing unless a view is wanted:
           // the bones are what is measured, and software drawing is slow.
           const draw=renderer.render.bind(renderer)
           renderer.render=(s,c)=>window.labDraw?draw(s,c):s.updateMatrixWorld()
           window.labStep=(n=1,ms=33)=>{for(let i=0;i<n;i++)frame(previous+ms)}
           frame(previous+33)`,
        ),
    })
  })
  // An avatar that never arrives: offline, or a failed download.
  if (lost) await page.route(/rocketbox\/[^/]+\.glb(\?|$)/, (route) => route.abort())
  await page.goto(server.resolvedUrls.local[0] + query, { timeout: 120000 })
  await page.waitForFunction(() => window.labEval, null, { timeout: 120000 })
  await page.addStyleTag({ content: '#toast,.toast,#hint,#hints{display:none!important}' })
  return page
}
const run = (page, code) => page.evaluate((c) => window.labEval(c), code)
const step = (page, n = 1, ms = 33) => page.evaluate(([n, ms]) => window.labStep(n, ms), [n, ms])
// Long enough for eased hands and eyes to arrive.
const settle = (page) => step(page, 8, 100)
const view = async (page, name) => {
  await page.evaluate(() => ((window.labDraw = true), window.labEval('renderView();0'), (window.labDraw = false)))
  await page.screenshot({ path: `${review}/${name}.png` })
}
// Project the visible bun and fillings through the driver's actual camera.
// Measure the nearest mesh vertex to the lips independently of the grip target.
async function bite(page, who) {
  const { top, gap, scale } = await run(page, `(() => {
    let burger
    inside.root.traverse(o => { if (o.visible && o.userData.hold?.high) burger = o })
    const lips = inside.figure.mouth(new T.Vector3())
    burger.updateWorldMatrix(true, true)
    camera.updateMatrixWorld()
    const p = new T.Vector3()
    burger.parent.localToWorld(lips)
    let top = 1, gap = Infinity
    burger.traverse(o => {
      if (!o.isMesh) return
      const pos = o.geometry.attributes.position
      for (let i = 0; i < pos.count; i++) {
        p.fromBufferAttribute(pos, i).applyMatrix4(o.matrixWorld)
        gap = Math.min(gap, p.distanceTo(lips))
        p.project(camera)
        if (Math.abs(p.z) < 1 && Math.abs(p.x) < 1) top = Math.min(top, (1 - p.y) / 2)
      }
    })
    return { top, gap, scale: burger.scale.x }
  })()`)
  console.log(who, 'bite', { top, gap, scale })
  assert(top > 0.66 && top < 0.95 && scale > 0.9, 'a full burger stays visible below the dashboard')
  assert(gap < 0.01, 'the bun meets the lips')
}
const steer = (page, turn) => page.evaluate((t) => (window.labTurn = t), turn)
const become = async (page, who, ready) => {
  await run(page, `customize.restore({...customize.snapshot(),characterName:'Lab',character:'${who}'});0`)
  if (ready)
    await page.waitForFunction((who) => window.labEval('inside.figure.probe()')?.key === who, who)
  await settle(page)
}
// The largest offset any bone of the walking player hands the GPU, with
// the player standing where the car is.
const footSkin = `(()=>{let most=0;avatar.root.position.copy(ride.root.position);avatar.root.updateMatrixWorld(true);avatar.worn()?.model.traverse((o)=>{if(!o.isSkinnedMesh)return;o.skeleton.update();const m=o.skeleton.boneMatrices;for(let i=12;i<m.length;i+=16)most=Math.max(most,Math.abs(m[i]),Math.abs(m[i+2]))});return most})()`
function faults(m, drink, hands) {
  const out = []
  if (!m) return ['the chosen character is not in the seat']
  if (m.fit > limits.stretch + 1e-6) out.push(`arms lengthened ${m.fit.toFixed(2)} times`)
  if (m.head > 0.01 || m.hair) out.push('head or hair in front of the eye')
  if (m.skin > limits.skin) out.push(`skin offsets of ${m.skin.toFixed(0)} m reach the GPU`)
  for (const side of ['L', 'R']) {
    const r = m[side],
      want = hands?.[side] ?? (drink && side === 'R' ? 'prop' : drink === 'water' && side === 'L' ? 'lid' : 'wheel')
    if (r.kind !== want) out.push(`${side} hand on ${r.kind}, not the ${want}`)
    if (r.miss > limits.miss) out.push(`${side} hand ${(r.miss * 100).toFixed(1)} cm short of the ${want}`)
    if (deg(r.bend) > limits.bend) out.push(`${side} wrist bent ${deg(r.bend).toFixed(0)}°`)
    if (Math.abs(deg(r.deviation)) > limits.deviation)
      out.push(`${side} wrist tilted sideways ${deg(r.deviation).toFixed(0)}°`)
    if (want === 'lid') continue
    if (r.off > limits.palm) out.push(`${side} hand ${(r.off * 100).toFixed(1)} cm off the ${want}`)
    // Read on the palm only where it closes round something.
    if (r.off != null || r.palm == null) {
      if (['smoke', 'prop'].includes(want) && r.off == null) out.push(`${side} hand on the ${want} was not measured`)
      if (want === 'prop' && r.tips.slice(1, 3).some((t) => t > limits.tip || t < -0.006))
        out.push(`${side} fingertips ${r.tips.slice(1, 3).map((t) => (t * 100).toFixed(1)).join(' ')} cm from the ${want}`)
      if (want !== 'sill' && r.elbowRise > 0) out.push(`${side} elbow ${(r.elbowRise * 100).toFixed(0)} cm above the shoulder`)
      continue
    }
    if (Math.abs(r.palm) > limits.palm) out.push(`${side} palm ${(r.palm * 100).toFixed(1)} cm off the ${want}`)
    // The four fingers close on it: none open, none through it.
    const tips = r.tips.slice(1)
    if (tips.some((t) => t > limits.tip + (drink ? 0.01 : 0) || t < -0.004))
      out.push(`${side} fingertips ${tips.map((t) => (t * 100).toFixed(1)).join(' ')} cm from the ${want}`)
    if (r.elbowRise > 0) out.push(`${side} elbow ${(r.elbowRise * 100).toFixed(0)} cm above the shoulder`)
  }
  return out
}
const row = (name, m) =>
  `${name.padEnd(22)} ` +
  ['L', 'R']
    .map((s) => {
      const r = m[s]
      return `${s} ${String(r.kind).padEnd(5)} miss ${(r.miss * 100).toFixed(1)} bend ${deg(r.bend).toFixed(0).padStart(2)}° side ${deg(r.deviation).toFixed(0).padStart(3)}° turn ${deg(r.twist).toFixed(0).padStart(3)}° tips ${(r.tips ?? []).slice(1).map((t) => (t * 100).toFixed(1)).join(' ')}`
    })
    .join(' | ')
try {
  const failures = []
  const note = (name, list) => list.forEach((f) => failures.push(`${name}: ${f}`))
  if (part !== 'fallback') {
    const page = await game('?mile=314.55&hour=11&view=driver')
    for (const who of part ? [part] : ['pf', 'pm']) {
      await become(page, who, true)
      const measure = async (name, drink, hands) => {
        const m = await run(page, 'inside.figure.probe()')
        if (review) await view(page, `cabin-${who}-${name.replace(' ', '-')}`)
        if (m) console.log(row(`${who} ${name}`, m))
        note(`${who} ${name}`, faults(m, drink, hands))
        return m
      }
      for (const [name, turn] of [['straight', 0], ['left', 0.75], ['right', -0.75]]) {
        await steer(page, turn)
        await settle(page)
        await measure(name)
      }
      const first = await run(page, 'inside.figure.probe()')
      console.log(`${who} arms ${first.L.reach.toFixed(3)} m, lengthened ${first.fit.toFixed(2)} times; largest skin offset ${first.skin.toFixed(2)} m`)
      // Lock to lock: the hands stay on the rim and no elbow jumps.
      let was = first,
        slide = 0
      for (let turn = -0.75; turn <= 0.9; turn += 0.075) {
        await steer(page, turn)
        await step(page, 1)
        const m = await run(page, 'inside.figure.probe()')
        for (const side of ['L', 'R']) {
          slide = Math.max(slide, Math.hypot(...m[side].elbow.map((x, i) => x - was[side].elbow[i])))
          if (m[side].miss > limits.miss) note(`${who} turning`, [`${side} hand ${(m[side].miss * 100).toFixed(1)} cm off the rim at ${turn.toFixed(2)}`])
        }
        was = m
      }
      console.log(`${who} lock to lock: an elbow moves at most ${(slide * 100).toFixed(1)} cm a frame`)
      if (slide > limits.slide) note(`${who} turning`, [`an elbow jumps ${(slide * 100).toFixed(1)} cm in a frame`])
      await steer(page, 0)
      await settle(page)
      for (const kind of ['coffee', 'water']) {
        await run(page, `pack.${kind}=2;${kind === 'coffee' ? 'pack.sips=2' : 'pack.ml=375'};pack.held='${kind}';store.use('${kind}');0`)
        for (const [name, pct] of [['hold', 0.16], ['sip', 0.52]]) {
          for (let i = 0; i < 400 && (await run(page, 'store.action?.pct ?? 1')) < pct; i++) await step(page, 1, 100)
          await measure(`${kind} ${name}`, kind)
        }
        for (let i = 0; i < 400 && (await run(page, '!!store.action')); i++) await step(page, 8, 100)
        await settle(page)
      }
      for (const [kind, steps] of [['food', [['chip', 0.3]]], ['meal', [['burger', 0.17], ['bite', 0.49]]]]) {
        // Start eating on the built body, then let the avatar arrive mid-action.
        // Its first seated frame must place the food before another frame runs.
        if (kind === 'food') await become(page, 'classic', false)
        if (kind === 'meal') await run(page, 'pack.bites=0')
        await run(page, `pack.${kind}=2;store.use('${kind}');0`)
        if (kind === 'food') {
          await step(page)
          assert.equal(await run(page, 'inside.figure.ready'), false)
          assert.equal(await run(page, 'store.action?.kind'), kind)
          await become(page, who, true)
        }
        for (const [name, pct] of steps) {
          for (let i = 0; i < 400 && (await run(page, 'store.action?.pct ?? 1')) < pct; i++) await step(page, 1, 100)
          await measure(name, kind)
          if (name === 'bite') await bite(page, who)
        }
        for (let i = 0; i < 400 && (await run(page, '!!store.action')); i++) await step(page, 8, 100)
        await settle(page)
      }
      // The arm along the door, a cigarette, and leaning out of the window.
      await run(page, 'orbit=0.4;trip.windowOpen=true;trip.arm=true;0')
      await step(page, 40, 100)
      await measure('arm on door', null, { L: 'sill' })
      await run(page, 'trip.arm=false;orbit=0;0')
      await step(page, 20, 100)
      await run(page, 'trip.lighters=3;cabinControl(4);0')
      for (const [name, age, hands] of [['lighting', 1.15, { L: 'smoke', R: 'lighter' }], ['cigarette', 3.6, { L: 'smoke' }], ['drawing', 11.5, { L: 'smoke' }]]) {
        for (let i = 0; i < 400 && (await run(page, 'trip.cig?.age ?? 99')) < age; i++) await step(page, 1, 50)
        await measure(name, null, hands)
      }
      await run(page, 'if(trip.smoking)cabinControl(4);trip.lean=true;0')
      await step(page, 40, 100)
      await measure('leaning out', null, { L: 'ledge', R: 'across' })
      await run(page, 'trip.lean=trip.windowOpen=false;0')
      await step(page, 30, 100)
      await measure('back inside')
      const walking = await run(page, footSkin)
      if (walking > limits.skin) note(`${who} on foot`, [`skin offsets of ${walking.toFixed(0)} m reach the GPU`])
    }
    await page.close()
    // Keep the original grip samples at their fixed times in the seated clip.
    const sweep = await game('?mile=314.55&hour=11&view=driver')
    await steer(sweep, 0)
    await run(sweep, 'trip.graphics=1;trip.density=0')
    for (const who of part ? [part] : ['pf', 'pm']) {
      await become(sweep, who, true)
      await lookAround(sweep, who)
      await settle(sweep)
      note(who + ' after looking back', faults(await run(sweep, 'inside.figure.probe()')))
    }
    await sweep.close()
    if (!part || part === 'pf') {
      const shop = await game('?district=sm&stop=bubueys&light=morning')
      await counterOrder(shop)
      await shop.close()
    }
  }
  if (!part || part === 'fallback') {
    // What this replaced: the built arms for every character, and avatars
    // skinned in world space. The same questions must find fault.
    const old = await game('?mile=314.55&hour=11&view=driver&cabin=classic&steady=off')
    await become(old, 'pf', false)
    await old.waitForFunction((code) => window.labEval(code) > 0, footSkin)
    const before = [...faults(await run(old, 'inside.figure.probe()'))]
    const walking = await run(old, footSkin)
    if (walking > limits.skin) before.push(`on foot, skin offsets of ${walking.toFixed(0)} m reach the GPU`)
    // The built body is still what an absent avatar leaves in the seat.
    const built = await run(old, `(()=>{let n=0;inside.root.traverse((o)=>{if(o.morphTargetInfluences&&o.visible&&o.parent.visible)n++});return n})()`)
    if (review) await view(old, 'cabin-built')
    await old.close()
    // And when the avatar cannot be had at all: the built body again, no errors.
    const lost = await game('?mile=314.55&hour=11&view=driver', true)
    await become(lost, 'pm', false)
    await lost.waitForTimeout(1500)
    await settle(lost)
    const without = await run(lost, `(()=>{let n=0;inside.root.traverse((o)=>{if(o.morphTargetInfluences&&o.visible&&o.parent.visible)n++});return [n,inside.figure.ready]})()`)
    if (review) await view(lost, 'cabin-lost')
    await lost.close()
    assert.equal(built, 2, 'without an avatar the built hands hold the wheel')
    assert.deepEqual(without, [2, false], 'an avatar that fails to load leaves the built hands on the wheel')
    assert.equal(before.length, 2, `the replaced cabin should fail twice; it failed: ${before.join('; ')}`)
    console.log(`What the cabin hands replaced fails: ${before.join('; ')}`)
  }
  assert.deepEqual(errors, [])
  assert.deepEqual(failures, [])
  console.log(`Cabin hands passed${part ? `: ${part}` : ''}`)
} finally {
  await browser.close()
  await server.close()
}
