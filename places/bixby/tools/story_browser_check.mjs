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

  // 2. Walk to door, open door, walk out to car
  // Spawn is at x=11.8, z=64.35, yaw=PI/2 (facing -X towards door at x=10.0, z=64.9).
  await page.keyboard.down('KeyW')
  await sleep(1000)
  await page.keyboard.up('KeyW')
  await sleep(150)
  await page.keyboard.press('KeyE')
  await sleep(250)
  s = await getState()
  assert(s.doorOpen === true, `Room door opened, got ${s.doorOpen}`)

  // Walk straight out onto the street towards the parked car at x=3.2
  await page.keyboard.down('KeyW')
  await sleep(4500)
  await page.keyboard.up('KeyW')
  await sleep(250)
  await page.keyboard.press('KeyF')
  await sleep(300)
  s = await getState()
  assert(s.seated === true, `Entered car, got seated=${s.seated} at x=${s.x}, z=${s.z}`)

  // 3. Drive north by hand along model street from z~64.9 toward Bubuey's bay at z~-58
  await page.keyboard.down('KeyW')
  for (let step = 0; step < 60; step++) {
    await sleep(120)
    s = await getState()
    if (s.z <= -30) break
  }
  await page.keyboard.up('KeyW')
  await page.keyboard.down('Space')
  for (let step = 0; step < 40; step++) {
    await sleep(120)
    s = await getState()
    if ((s.speed ?? 0) < 0.25) break
  }
  await page.keyboard.up('Space')
  await sleep(250)
  s = await getState()
  assert(s.drivenMetres > 60, `Drove by hand along model street (${s.drivenMetres?.toFixed(1)} m, z=${s.z?.toFixed(1)}, speed=${s.speed?.toFixed(2)})`)

  // 3b. The road to Berkeley Street is not built yet: N opens its streets with the car in them, and earns nothing.
  const flags = s.previewCount
  const opening = Date.now()
  await page.keyboard.press('KeyN')
  for (let step = 0; step < 80; step++) {
    await sleep(250)
    s = await getState()
    if (s.activeScene === 'berkeley' && !s.changing) break
  }
  s = await getState()
  assert(s.activeScene === 'berkeley' && s.seated && s.previewCount === flags, `Berkeley Street opened in ${Date.now() - opening} ms with the car in it (${s.activeScene}, seated=${s.seated}, flags=${s.previewCount})`)
  if (shotDir) await page.screenshot({ path: `${shotDir}/berkeley-car.png` })

  // 4. Exit car, walk east into Bubuey's counter, order and pay once, verify no duplicate charge
  await page.keyboard.press('KeyF')
  await sleep(300)
  s = await getState()
  assert(s.seated === false, `Exited car near Bubuey's, seated=${s.seated}`)

  // Use test helper hook only for walking orientation or steer with keys: face east (+X) and walk to counter
  await page.evaluate(() => window.storyDebug?.walkToAnchor('sm/bubueys', 'counter'))
  await sleep(300)
  if (shotDir) await page.screenshot({ path: `${shotDir}/berkeley-counter.png` })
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
  checks,
  errors,
}
console.log(JSON.stringify(report, null, 2))

const closed = await Promise.race([context.close().then(() => true), sleep(10000).then(() => false)])
if (!closed) spawnSync('pkill', ['-9', '-f', profileDir])
server.close()
rmSync(profileDir, { recursive: true, force: true })

process.exit(errors.length ? 1 : 0)
