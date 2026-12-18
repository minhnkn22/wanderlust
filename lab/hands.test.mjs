// The default players' hands on a coffee and a water bottle, measured on the
// bones the game draws: a wrist that stays near straight, a palm and
// fingertips on the surface, an upright drink, a rim that reaches the mouth
// and an elbow below the shoulder. `?hold=off` is the whole-body bridged
// pose this replaced; it must fail the same limits, so the check has teeth.
// REVIEW=<dir> also saves the views.
import assert from 'node:assert/strict'
import { mkdirSync } from 'node:fs'
import { chromium } from 'playwright'
import { createServer } from 'vite'
const server = await createServer({
  server: { hmr: false, port: 5083, host: '127.0.0.1' },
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
const page = await browser.newPage({ viewport: { width: 900, height: 900 } })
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
try {
  const failures = []
  let before = 0
  for (const who of ['pf', 'pm'])
    for (const kind of ['coffee', 'water'])
      for (const [name, query] of cases) {
        if (process.env.ONLY && !new RegExp(process.env.ONLY).test(`${who} ${kind} ${name}`)) continue
        const now = await measure(who, kind, name, query, false)
        console.log(now.row)
        for (const f of now.faults) failures.push(`${who} ${kind} ${name}: ${f}`)
        if (process.env.BEFORE || name === 'carry' || name === 'sip') {
          const was = await measure(who, kind, name, query, true)
          console.log(was.row, was.faults.length ? '' : '(no fault)')
          before += was.faults.length
        }
      }
  assert.deepEqual(errors, [])
  assert.deepEqual(failures, [])
  assert(before >= 8, `the replaced pose should fail these limits; it failed ${before}`)
  console.log(`Hands passed; the replaced pose fails ${before} of the same limits`)
} finally {
  await browser.close()
  await server.close()
}
