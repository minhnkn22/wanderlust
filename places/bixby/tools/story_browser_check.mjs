// Playwright browser verification and measurement script for Slice 1 story web page.
// Uses its own port (default 8031) and never modifies godot/tests/browser/try.mjs.
//
// Modes:
//   --mode room    First proof: open guest room, press W to move, verify position changed.
//   --mode story   Full story: opening cards -> door -> car -> manual drive -> Bubuey's order (single charge)
//                  -> 13 labelled cuts -> Fort Point -> drive/walk to 775 Bush St -> check in -> end card (17/17) -> free roam.
//
// Usage:
//   PLAYWRIGHT_BROWSERS_PATH=~/Wanderlust-native/tools/playwright node places/bixby/tools/story_browser_check.mjs \
//       --page ~/Wanderlust-native/work/story/page --port 8031 --mode room

import { createServer } from 'node:http'
import { execFileSync, spawnSync } from 'node:child_process'
import { existsSync, mkdtempSync, rmSync } from 'node:fs'
import { createRequire } from 'node:module'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'

const pwPaths = [
  join(process.cwd(), 'node_modules/playwright/index.js'),
  join(process.env.HOME, 'wanderlust/node_modules/playwright/index.js'),
]
const pwEntry = pwPaths.find((p) => existsSync(p))
if (!pwEntry) {
  console.error('Could not locate playwright in:', pwPaths.join(', '))
  process.exit(2)
}
const { chromium } = createRequire(import.meta.url)(pwEntry)

const args = process.argv.slice(2)
const arg = (flag, fallback) => {
  const idx = args.indexOf(flag)
  return idx >= 0 && idx + 1 < args.length ? args[idx + 1] : fallback
}

const pageDir = arg('--page', '')
const port = Number(arg('--port', '8031'))
const mode = arg('--mode', 'room')
// A folder for pictures on the way, or none.
const shotDir = arg('--shots', '')
const atum = process.env.ATUM ?? join(process.env.HOME, 'anka-world')
if (!pageDir) {
  console.error('--page FOLDER is required')
  process.exit(2)
}

const { handler } = await import(pathToFileURL(join(atum, 'tools/play/web/serve.mjs')))
const server = createServer(handler(pageDir))
await new Promise((resolve) => server.listen(port, '127.0.0.1', resolve))
const url = `http://127.0.0.1:${port}/`

const profileDir = mkdtempSync(join(tmpdir(), 'story-check-'))
const context = await chromium.launchPersistentContext(profileDir, {
  viewport: { width: 1280, height: 720 },
  deviceScaleFactor: 1,
  channel: 'chrome',
  headless: true,
  args: [
    '--use-angle=metal',
    '--enable-gpu',
    '--ignore-gpu-blocklist',
    '--enable-precise-memory-info',
    '--mute-audio',
  ],
})

const page = context.pages()[0] ?? (await context.newPage())
const errors = []
const logs = []
let transferBytes = 0
let firstMoveBytes = 0

page.on('console', (m) => {
  const t = m.text()
  logs.push(t)
  if (/^(ERROR:|SCRIPT ERROR:)/.test(t) || m.type() === 'error') {
    errors.push(t.slice(0, 300))
  }
})
page.on('pageerror', (e) => errors.push('PAGEERROR: ' + String(e).slice(0, 300)))
page.on('crash', () => errors.push('CRASHED'))
page.on('response', (r) => {
  if (r.status() === 200) {
    const cl = Number(r.headers()['content-length'] ?? 0)
    if (cl > 0) transferBytes += cl
  }
})

await page.addInitScript(() => {
  indexedDB.deleteDatabase('/userfs')
  indexedDB.deleteDatabase('/home/web_user')
  // How loud it is on its way to the loudspeakers, four times a second.
  const heard = window.__heard = [], link = AudioNode.prototype.connect
  AudioNode.prototype.connect = function (to, ...more) {
    const out = link.call(this, to, ...more)
    if (to instanceof AudioDestinationNode && !this.watched) {
      this.watched = true
      const ear = this.context.createAnalyser(), wave = new Float32Array(ear.fftSize = 8192)
      link.call(this, ear)
      setInterval(() => { ear.getFloatTimeDomainData(wave); heard.push(Math.sqrt(wave.reduce((a, v) => a + v * v, 0) / wave.length)) }, 250)
    }
    return out
  }
  window.__frames = []
  let last = 0
  const tick = (t) => {
    if (last) window.__frames.push(t - last)
    last = t
    requestAnimationFrame(tick)
  }
  requestAnimationFrame(tick)
})

const tStart = Date.now()
await page.goto(url, { waitUntil: 'commit' })
await page.waitForFunction(() => window.curtain === 'open' && window.storyState?.ready === true, null, {
  timeout: 90000,
})
const readyMs = Date.now() - tStart
firstMoveBytes = transferBytes

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
const getState = () => page.evaluate(() => window.storyState ?? null)

function sampleChromeMemoryMb(dirTag) {
  try {
    const raw = execFileSync('ps', ['-axo', 'pid=,rss=,command='], { encoding: 'utf8' })
    let pageKb = 0
    let gpuKb = 0
    let totalKb = 0
    for (const line of raw.split('\n')) {
      if (!line.includes(dirTag)) continue
      const m = line.trim().match(/^(\d+)\s+(\d+)\s+(.*)$/)
      if (!m) continue
      const rssKb = Number(m[2])
      const cmd = m[3]
      totalKb += rssKb
      if (cmd.includes('--type=gpu-process')) gpuKb += rssKb
      else if (cmd.includes('--type=renderer')) pageKb += rssKb
    }
    return {
      pageMb: Math.round(pageKb / 1024),
      gpuMb: Math.round(gpuKb / 1024),
      totalMb: Math.round(totalKb / 1024),
    }
  } catch {
    return { pageMb: 0, gpuMb: 0, totalMb: 0 }
  }
}

await page.focus('#canvas')
await sleep(300)

const checks = []
const drives = []
const assert = (ok, msg) => {
  checks.push({ ok: Boolean(ok), msg })
  if (!ok) errors.push('ASSERT FAILED: ' + msg)
}

if (mode === 'room') {
  const before = await getState()
  await page.keyboard.down('KeyW')
  await sleep(1100)
  await page.keyboard.up('KeyW')
  await sleep(200)
  const after = await getState()
  const moved = Math.hypot((after.x ?? 0) - (before.x ?? 0), (after.z ?? 0) - (before.z ?? 0))
  assert(moved > 0.3, `Player moved in room: ${moved.toFixed(2)} m (before=${JSON.stringify(before)}, after=${JSON.stringify(after)})`)
} else if (mode === 'story') {
  // 1. Opening cards (3 cards)
  let s = await getState()
  assert(s.cardIndex === 0, `Starts on opening card 1 (index 0), got ${s.cardIndex}`)
  assert(s.previewCount === 1, `Starts with 1 preview flag (dewey), got ${s.previewCount}`)
  for (let i = 0; i < 3; i++) {
    await page.keyboard.press('Enter')
    await sleep(250)
  }
  s = await getState()
  assert(s.cardIndex === -1, `Opening cards closed, got ${s.cardIndex}`)

  // 2. One wakes looking at the door. Walk to it, open it, go out over the porch to the car.
  const shoot = async (name) => { if (shotDir) await page.screenshot({ path: `${shotDir}/${name}.png` }) }
  const frames = () => page.evaluate(() => {
    const f = window.__frames.splice(0).sort((a, b) => a - b)
    return f.length ? `median ${f[f.length >> 1].toFixed(1)} ms, 95% ${f[Math.floor(f.length * 0.95)].toFixed(1)}, worst ${f.slice(-3).map((v) => v.toFixed(0)).join(' ')}, ${sampleless(f)}` : 'none'
    function sampleless(f) { return `${f.filter((v) => v > 100).length} over 100 ms of ${f.length}` }
  })
  await shoot('dewey-room')
  const loud = {}, listen = async (where) => { loud[where] = await page.evaluate(() => { const f = window.__heard.splice(0); return f.length ? +(f.reduce((a, v) => a + v, 0) / f.length).toFixed(5) : 0 }) }
  await listen('start')
  assert(s.drawn.join() === 'sm/dewey', `Only the room is drawn (${s.drawn})`)
  await page.keyboard.down('KeyW')
  await sleep(1300)
  await page.keyboard.up('KeyW')
  await sleep(150)
  await page.keyboard.press('KeyE')
  await sleep(1100)
  s = await getState()
  assert(s.doorOpen === true, `Room door opened, got ${s.doorOpen}`)
  await page.keyboard.down('KeyW')
  await sleep(4000)
  await page.keyboard.up('KeyW')
  await sleep(250)
  await shoot('dewey-forecourt')
  await listen('steps')
  await page.keyboard.press('KeyF')
  await sleep(1500)
  s = await getState()
  assert(s.seated === true, `Entered car, got seated=${s.seated} at x=${s.x}, z=${s.z}`)
  console.error('room and forecourt:', await frames())

  // 3. Off the forecourt by hand, then the car drives itself along the real street for a while.
  await shoot('dewey-wheel')
  await page.keyboard.down('KeyW')
  await sleep(1500)
  await page.keyboard.up('KeyW')
  await sleep(200)
  s = await getState()
  assert(s.drivenMetres > 2, `Drove off by hand (${s.drivenMetres?.toFixed(1)} m)`)
  await page.keyboard.press('KeyG')
  await sleep(400)
  s = await getState()
  assert(s.itself, 'The car drives itself to breakfast')
  const setOff = s.drivenMetres
  for (let part = 0; part < 4; part++) {
    await sleep(8000)
    await shoot(`dewey-drive-${part}`)
    s = await getState()
    drives.push(`${s.drivenMetres.toFixed(0)} m: ${await frames()}`)
  }
  await listen('drive')
  assert(s.drivenMetres > setOff + 90 && s.itself, `It gets on (${(s.drivenMetres - setOff).toFixed(0)} m in 32 s)`)

  // 3b. The rest of the 3.7 km is driven in a test of its own. Set down in the bay, still in the car.
  await page.evaluate(() => window.storyDebug?.walkToAnchor('sm/bubueys', 'bay'))
  await sleep(4000)
  s = await getState()
  assert(s.seated && s.drawn.join() === 'sm/bubueys', `At Bubuey's in the car, and the room is gone (${s.drawn})`)
  await shoot('berkeley-car')

  // 4. Exit car, walk east into Bubuey's counter, order and pay once, verify no duplicate charge
  await page.keyboard.press('KeyF')
  await sleep(300)
  s = await getState()
  assert(s.seated === false, `Exited car near Bubuey's, seated=${s.seated}`)

  // Use test helper hook only for walking orientation or steer with keys: face east (+X) and walk to counter
  await page.evaluate(() => window.storyDebug?.walkToAnchor('sm/bubueys', 'counter'))
  await sleep(300)
  await listen('arrival')
  await shoot('berkeley-counter')
  if (shotDir) {
    for (const id of ['berkeley', 'bay', 'mouth', 'seat', 'counter', 'ref12', 'ref43', 'ref22', 'ref29', 'shelves']) {
      await page.evaluate((id) => window.storyDebug.view('sm/bubueys', id), id)
      await sleep(1200)
      await shoot(`cafe-${id}`)
    }
    await page.evaluate(() => window.storyDebug.view())
    await sleep(300)
  }
  await listen('café')
  assert(loud.steps > 0.0003 && loud.drive > 0.0005 && loud['café'] > 0.0001, `One hears it (${JSON.stringify(loud)})`)
  const light = await page.evaluate(() => window.atumRenderer)
  assert(light?.light > 10 && light.strange === 0, `Sun and sky are one light (${JSON.stringify(light)})`)
  const cashBefore = (await getState()).cashCents
  await page.keyboard.press('KeyE')
  await sleep(300)
  s = await getState()
  assert(s.previewCount === 2, `Paid breakfast earned berkeley (previewCount=${s.previewCount})`)
  assert(s.cashCents === cashBefore - 2013, `Charged $20.13 once (before=${cashBefore}, after=${s.cashCents})`)

  // Repeat press E: must NOT charge again
  await page.keyboard.press('KeyE')
  await sleep(300)
  s = await getState()
  assert(s.cashCents === cashBefore - 2013, `No duplicate charge on repeat order (cash=${s.cashCents})`)

  // 5. Advance through the 13 unbuilt legs + Fort Point (14 presses of N)
  const drivenBeforeCuts = s.drivenMetres
  const cashBeforeCuts = s.cashCents
  // The curtain between two scenes takes no keys.
  for (let i = 0; i < 80; i++) {
    s = await getState()
    if (s.previewCount >= 16 && !s.changing) break
    if (!s.changing) await page.keyboard.press('KeyN')
    await sleep(220)
  }
  s = await getState()
  assert(s.activeScene === 'sf', `Arrived in SF scene (${s.activeScene})`)
  assert(s.previewCount === 16, `Reached Fort Point with 16 preview stamps (${s.previewCount})`)
  assert(Math.abs(s.drivenMetres - drivenBeforeCuts) < 0.01, `Cuts credited zero simulated mileage (${s.drivenMetres} vs ${drivenBeforeCuts})`)
  assert(s.cashCents === cashBeforeCuts, `Cuts credited zero road pay (${s.cashCents} vs ${cashBeforeCuts})`)

  // 6. Move to Golden Gate Hotel desk at 775 Bush Street, check in, verify end card (17/17) and free roam
  await page.evaluate(() => window.storyDebug?.walkToAnchor('sf/golden-gate', 'desk'))
  await sleep(300)
  await page.keyboard.press('KeyE')
  await sleep(300)
  s = await getState()
  assert(s.previewCount === 17, `Checked in with 17 preview stamps (${s.previewCount})`)
  assert(s.productionCount === 0, `Production stamps remain 0 for preview cuts (${s.productionCount})`)
  assert(s.endCardOpen === true, `End card shown (${s.endCardOpen})`)

  await page.keyboard.press('Enter')
  await sleep(300)
  s = await getState()
  assert(s.endCardOpen === false && s.freeRoam === true, `Free roam active after closing end card (endCard=${s.endCardOpen}, freeRoam=${s.freeRoam})`)
}

// Measure steady frames over 3 seconds
await page.evaluate(() => { window.__frames = [] })
await sleep(3000)
const frameStats = await page.evaluate(() => {
  const f = window.__frames.slice().sort((a, b) => a - b)
  if (!f.length) return { count: 0, medianMs: 0, p95Ms: 0, maxMs: 0, jsHeapMb: 0 }
  return {
    count: f.length,
    medianMs: Number(f[f.length >> 1].toFixed(1)),
    p95Ms: Number(f[Math.floor(f.length * 0.95)].toFixed(1)),
    maxMs: Number(f[f.length - 1].toFixed(1)),
    jsHeapMb: Math.round((performance.memory?.totalJSHeapSize ?? 0) / 1e6),
  }
})
const mem = sampleChromeMemoryMb(profileDir)
const scenes = logs.filter((l) => /^(SCENE|PART) /.test(l))

const report = {
  mode,
  url,
  readyMs,
  bytesBeforeMove: firstMoveBytes,
  totalTransferBytes: transferBytes,
  memory: mem,
  frames: frameStats,
  scenes,
  drives,
  checks,
  errors,
}
console.log(JSON.stringify(report, null, 2))

const closed = await Promise.race([context.close().then(() => true), sleep(10000).then(() => false)])
if (!closed) spawnSync('pkill', ['-9', '-f', profileDir])
server.close()
rmSync(profileDir, { recursive: true, force: true })

process.exit(errors.length ? 1 : 0)
