// The default players' hands on a coffee and a water bottle, then on a packet,
// a lunch box, a chip, a burger, a cigarette and its lighter, a handlebar and
// a fishing rod, measured on the
// bones the game draws: a wrist that stays near straight, a palm and
// fingertips on the surface, an upright drink, a rim that reaches the mouth
// and an elbow below the shoulder. `?hold=off` is the whole-body bridged
// pose this replaced; it must fail the same limits, so the check has teeth.
// REVIEW=<dir> also saves the views. PART=pf-drinks, pf-things, pm-drinks or
// pm-things runs a quarter of it, so the four can run side by side.
import assert from 'node:assert/strict'
import { mkdirSync } from 'node:fs'
import { chromium } from 'playwright'
import { createServer } from 'vite'
const parts = [undefined, 'pf-drinks', 'pf-things', 'pm-drinks', 'pm-things'],
  part = process.env.PART || undefined
assert(parts.includes(part), `PART is one of ${parts.slice(1).join(', ')}, not ${part}`)
const server = await createServer({
  server: { hmr: false, port: 5083 + parts.indexOf(part) * 100, host: '127.0.0.1' },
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
// Limits, in degrees and metres. A hand around a cup sits bent back a
// little; more than 40 degrees in any direction, or 25 sideways, reads broken.
const limits = { bend: 40, deviation: 25, palm: 0.012, tip: 0.03, rim: 0.03, tilt: 14 }
const cases = [
  ['carry', ''],
  ['walk', '&walk=1&phase=1.2'],
  ['walk-b', '&walk=1&phase=4.3'],
  ['raise', '&act=0.3'],
  ['sip', '&act=0.52'],
  ['seated', '&sit=1'],
  ['seated-sip', '&sit=1&act=0.52'],
]
// The same for things pinched, cupped or held between two fingers: how far the
// hand is from its place on the thing, and the first two fingertips from it.
const grips = [
  ['packet', 'carry=food'],
  ['packet-walk', 'carry=food&walk=1&phase=1.2'],
  ['box', 'carry=meal'],
  ['box-seated', 'carry=meal&sit=1'],
  ['chip', 'carry=food&act=0.3', 'L'],
  ['chip-seated', 'carry=food&act=0.3&sit=1', 'L'],
  ['burger', 'carry=meal&act=0.17'],
  ['burger-bite', 'carry=meal&act=0.49'],
  ['burger-seated', 'carry=meal&act=0.49&sit=1'],
  ['light', 'smoke=1.15', 'L'],
  ['cigarette', 'smoke=3.6'],
  ['cigarette-walk', 'smoke=3.6&walk=1&phase=4.3'],
  ['cigarette-seated', 'smoke=3.6&sit=1'],
  ['draw', 'smoke=11.5'],
  ['bike', 'gear=bike', 'L'],
  ['rod', 'gear=rod', 'L'],
]
const page = await browser.newPage({ viewport: { width: 700, height: 700 } })
page.setDefaultTimeout(60000)
const errors = []
page.on('pageerror', (e) => errors.push(e.message))
async function measure(who, kind, name, query, off) {
  await page.goto(
    `${server.resolvedUrls.local[0]}?lab=rocketbox&set=player&one=1&as=${who}&carry=${kind}${query}&t=2.2&yaw=${process.env.YAW ?? -40}&shot=${/sip|raise/.test(name) ? 'sip' : 'arm'}${off ? '&hold=off&play=1' : ''}`,
  )
  await page.waitForFunction(() => document.documentElement.dataset.ready)
  // The replaced pose eases in from the clip over a third of a second.
  if (off) await page.waitForTimeout(700)
  if (review)
    await page.screenshot({ path: `${review}/${off ? 'before' : 'after'}-${who}-${kind}-${name}.png` })
  const [m] = await page.evaluate(() => globalThis.handsProbe())
  const faults = []
  const r = m.R
  if (deg(r.bend) > limits.bend) faults.push(`wrist bent ${deg(r.bend).toFixed(0)}°`)
  if (Math.abs(deg(r.deviation)) > limits.deviation)
    faults.push(`wrist tilted sideways ${deg(r.deviation).toFixed(0)}°`)
  if (Math.abs(r.palm) > limits.palm) faults.push(`palm ${(r.palm * 100).toFixed(1)} cm off the ${kind}`)
  // The four fingers close on it: none open, none through it.
  const tips = r.tips.slice(1)
  if (tips.some((t) => t > limits.tip || t < -0.004))
    faults.push(`fingertips ${tips.map((t) => (t * 100).toFixed(1)).join(' ')} cm from the surface`)
  if (/sip/.test(name)) {
    if (m.rim > limits.rim) faults.push(`rim ${(m.rim * 100).toFixed(1)} cm from the mouth`)
  } else if (!/raise/.test(name) && deg(m.tilt) > limits.tilt)
    faults.push(`${kind} tipped ${deg(m.tilt).toFixed(0)}°`)
  if (r.elbowRise > 0) faults.push(`elbow ${(r.elbowRise * 100).toFixed(0)} cm above the shoulder`)
  return {
    faults,
    row: `${off ? 'before' : 'after '} ${who} ${kind.padEnd(6)} ${name.padEnd(10)} bend ${deg(r.bend).toFixed(0).padStart(3)}° side ${deg(r.deviation).toFixed(0).padStart(4)}° turn ${deg(r.twist).toFixed(0).padStart(4)}° palm ${(r.palm * 100).toFixed(1).padStart(5)} cm tips ${tips.map((t) => (t * 100).toFixed(1)).join(' ')} rim ${(m.rim * 100).toFixed(1)} elbow ${(r.elbowRise * 100).toFixed(0)}`,
  }
}
async function grip(who, name, query, both) {
  await page.goto(
    `${server.resolvedUrls.local[0]}?lab=rocketbox&set=player&one=1&as=${who}&${query}&t=2.2&yaw=${process.env.YAW ?? -40}&shot=${/bite|chip|draw|light/.test(name) ? 'sip' : /^(packet|box)$/.test(name) ? 'thumb' : 'arm'}`,
  )
  await page.waitForFunction(() => document.documentElement.dataset.ready)
  if (review) await page.screenshot({ path: `${review}/after-${who}-${name}.png` })
  const [m] = await page.evaluate(() => globalThis.handsProbe())
  const faults = [],
    rows = []
  for (const side of both ? ['R', 'L'] : ['R']) {
    const r = m[side]
    if (!r.held) {
      faults.push(`${side} hand holds nothing`)
      continue
    }
    // Round things are read on the palm, the others where they are held.
    const off = r.off ?? Math.abs(r.palm)
    rows.push(`${side} bend ${deg(r.bend).toFixed(0).padStart(3)}° side ${deg(r.deviation).toFixed(0).padStart(4)}° turn ${deg(r.twist).toFixed(0).padStart(4)}° off ${(off * 100).toFixed(1)} cm tips ${r.tips.map((t) => (t * 100).toFixed(1)).join(' ')} elbow ${(r.elbowRise * 100).toFixed(0)}`)
    if (deg(r.bend) > limits.bend) faults.push(`${side} wrist bent ${deg(r.bend).toFixed(0)}°`)
    if (Math.abs(deg(r.deviation)) > limits.deviation) faults.push(`${side} wrist tilted sideways ${deg(r.deviation).toFixed(0)}°`)
    if (off > limits.palm) faults.push(`${side} hand ${(off * 100).toFixed(1)} cm off`)
    // The thumb must oppose the fingers and land past the back edge.
    // Unsigned distance alone also passes on the fingers' side.
    if (/packet|box/.test(name) || (name.startsWith('chip') && side === 'L')) {
      rows.push(`thumb ${Math.round(r.thumb * 1000)} mm at ${Math.round(r.depth * 1000)} mm`)
      if (!(Math.abs(r.thumb) < 0.005 && Math.abs(r.depth) < 0.067 && r.depth - r.joint > 0.016))
        faults.push(`${side} thumb misses the far face (${r.thumb}, depth ${r.depth}, joint ${r.joint})`)
    }
    // Beside a cigarette the fingertips pass it.
    if (!r.slot && r.tips.slice(1, 3).some((t) => t > limits.tip || t < -0.006))
      faults.push(`${side} fingertips ${r.tips.slice(1, 3).map((t) => (t * 100).toFixed(1)).join(' ')} cm from it`)
    if (r.elbowRise > 0) faults.push(`${side} elbow ${(r.elbowRise * 100).toFixed(0)} cm above the shoulder`)
  }
  return { faults, row: `after  ${who} ${name.padEnd(16)} ${rows.join(' | ')}` }
}
try {
  const failures = []
  let before = 0
  const only = (name) => !process.env.ONLY || new RegExp(process.env.ONLY).test(name)
  async function drinks(who, kind) {
    for (const [name, query] of cases) {
      if (!only(`${who} ${kind} ${name}`)) continue
      const now = await measure(who, kind, name, query, false)
      console.log(now.row)
      for (const f of now.faults) failures.push(`${who} ${kind} ${name}: ${f}`)
      if (process.env.BEFORE || name === 'carry' || name === 'sip') {
        const was = await measure(who, kind, name, query, true)
        console.log(was.row, was.faults.length ? '' : '(no fault)')
        before += was.faults.length
      }
    }
  }
  async function things(who) {
    for (const [name, query, left] of grips) {
      if (!only(`${who} ${name}`)) continue
      const now = await grip(who, name, query, !!left)
      console.log(now.row)
      for (const f of now.faults) failures.push(`${who} ${name}: ${f}`)
    }
  }
  for (const who of ['pf', 'pm']) {
    if (!part || part === `${who}-drinks`) for (const kind of ['coffee', 'water']) await drinks(who, kind)
    if (!part || part === `${who}-things`) await things(who)
  }
  assert.deepEqual(errors, [])
  assert.deepEqual(failures, [])
  if (!process.env.ONLY && !part?.endsWith('things'))
    assert(before >= (part ? 4 : 8), `the replaced pose should fail these limits; it failed ${before}`)
  console.log(`Hands passed${part ? `: ${part}` : ''}; the replaced pose fails ${before} of the same limits`)
} finally {
  await browser.close()
  await server.close()
}
