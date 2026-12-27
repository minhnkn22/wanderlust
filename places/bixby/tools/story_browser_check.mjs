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
import { existsSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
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
const dpr = Number(arg('--dpr', '1'))
const recordOut = arg('--record', '')
const atum = process.env.ATUM ?? join(process.env.HOME, 'anka-world')
if (!['room', 'story', 'road'].includes(mode)) throw new Error('Unknown mode ' + mode)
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
  deviceScaleFactor: dpr,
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

// While the check itself holds a road back, the page rightly complains that it does not come.
let heldBack = false
page.on('console', (m) => {
  const t = m.text()
  logs.push(t)
  if (heldBack && /has not come|push_warning|net::ERR_FAILED/.test(t)) return
  if (
    /(?:^|\s)(?:ERROR:|SCRIPT ERROR:|SHADER ERROR:)|shader (?:compilation|linking) failed/i.test(t) ||
    (/shader/i.test(t) && /(error|failed|MAX_TEXTURE_IMAGE_UNITS)/i.test(t)) ||
    m.type() === 'error'
  ) {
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

await page.addInitScript((rec) => {
  if (rec) window.atumAheadRecord = true
  if (!sessionStorage.getItem('storyKeepSave')) {
    indexedDB.deleteDatabase('/userfs')
    indexedDB.deleteDatabase('/home/web_user')
  }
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
}, Boolean(recordOut))

const tStart = Date.now()
await page.goto(url, { waitUntil: 'commit' })
await page.waitForFunction(() => window.curtain === 'open' && window.storyState?.ready === true, null, {
  timeout: 90000,
})
const readyMs = Date.now() - tStart
firstMoveBytes = transferBytes
// Reset frame samples once the first card is visible so post-start frame times exclude boot.
await page.evaluate(() => { window.__frames = [] })

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
const getState = () => page.evaluate(() => window.storyState ?? null)

function footprintMb(pid) {
  try {
    const out = execFileSync('footprint', ['-p', String(pid)], { encoding: 'utf8', timeout: 10000 })
    const m = out.match(/phys_footprint:\s*([\d.]+)\s*(KB|MB|GB|B)/i)
    if (!m) return null
    const val = Number(m[1])
    const unit = m[2].toUpperCase()
    if (unit === 'GB') return Math.round(val * 1024)
    if (unit === 'MB') return Math.round(val)
    if (unit === 'KB') return Math.round(val / 1024)
    return Math.round(val / (1024 * 1024))
  } catch {
    return null
  }
}

function sampleChromeMemoryMb(dirTag) {
  try {
    const raw = execFileSync('ps', ['-axo', 'pid=,rss=,command='], { encoding: 'utf8' })
    let pageKb = 0
    let gpuKb = 0
    let totalKb = 0
    let pageFoot = 0
    let gpuFoot = 0
    for (const line of raw.split('\n')) {
      if (!line.includes(dirTag)) continue
      const m = line.trim().match(/^(\d+)\s+(\d+)\s+(.*)$/)
      if (!m) continue
      const pid = Number(m[1])
      const rssKb = Number(m[2])
      const cmd = m[3]
      totalKb += rssKb
      if (cmd.includes('--type=gpu-process')) {
        gpuKb += rssKb
        gpuFoot += footprintMb(pid) ?? Math.round(rssKb / 1024)
      } else if (cmd.includes('--type=renderer')) {
        pageKb += rssKb
        pageFoot += footprintMb(pid) ?? Math.round(rssKb / 1024)
      }
    }
    return {
      pageMb: Math.round(pageKb / 1024),
      gpuMb: Math.round(gpuKb / 1024),
      totalMb: Math.round(totalKb / 1024),
      pageFootprintMb: pageFoot,
      gpuFootprintMb: gpuFoot,
    }
  } catch {
    return { pageMb: 0, gpuMb: 0, totalMb: 0, pageFootprintMb: 0, gpuFootprintMb: 0 }
  }
}

await page.focus('#canvas')
await sleep(300)

const checks = []
const drives = []
const roadSamples = []
const assert = (ok, msg) => {
  checks.push({ ok: Boolean(ok), msg })
  if (!ok) errors.push('ASSERT FAILED: ' + msg)
}

if (mode === 'road') {
  // Drive all 3 neighbouring Big Sur stretches (point_sur -> little_sur -> bixby) inside the story,
  // sampling frame times (median/p95/worst), tab + GPU footprint, and transfer bytes after each stretch.
  const shoot = async (name) => { if (shotDir) await page.screenshot({ path: `${shotDir}/${name}.png` }) }
  const sampleFrames = () => page.evaluate(() => {
    const f = window.__frames.splice(0).sort((a, b) => a - b)
    if (!f.length) return { count: 0, medianMs: 0, p95Ms: 0, maxMs: 0, over100: 0 }
    return {
      count: f.length,
      medianMs: Number(f[f.length >> 1].toFixed(1)),
      p95Ms: Number(f[Math.floor(f.length * 0.95)].toFixed(1)),
      maxMs: Number(f[f.length - 1].toFixed(1)),
      over100: f.filter((v) => v > 100).length,
    }
  })
  const waitIdle = async (pred, timeoutMs = 45000) => {
    const end = Date.now() + timeoutMs
    while (Date.now() < end) {
      const st = await getState()
      if (pred(st)) return st
      await sleep(250)
    }
    return await getState()
  }

  // Skip intro cards, verify insides mask restored after warm-up, then test offline resilience (Bug b) before entering Big Sur.
  await page.keyboard.press('Space')
  await sleep(300)
  let s = await getState()
  assert(s.insides === true, `Camera renders insides layer after warm-up (insides=${s.insides})`)

  // Bug (b): block point_sur fetch with short timeout -> player stays playable in Santa Monica with plain notice.
  if (!recordOut) {
    const blockRoad = (route) => route.abort()
    heldBack = true
    await page.route('**/parts/data/stretches/point_sur/**', blockRoad)
    // No short limit here: a player without a line is told after eight seconds, not after a minute.
    await page.evaluate(() => window.storyDebug?.jumpScene('big_sur'))
    await waitIdle((st) => st?.changing, 5000)
    const dark = Date.now()
    s = await waitIdle((st) => st && !st.changing, 40000)
    assert(!s.changing && Date.now() - dark < 14000, `Without a line the player is told soon (${Date.now() - dark} ms)`)
    assert(s.activeScene === 'sm' && s.drawn?.includes('sm/dewey'), `Offline road failure kept player in sm with room drawn (scene=${s.activeScene}, drawn=${s.drawn})`)
    assert(String(s.notice || '').includes('Could not load Highway 1'), `Offline road failure showed plain notice (${s.notice})`)
    await page.unroute('**/parts/data/stretches/point_sur/**', blockRoad)
    heldBack = false
  }
  await page.evaluate(() => { window.storyDebug?.jumpScene('big_sur') })
  s = await waitIdle((st) => st?.activeScene === 'big_sur' && !st.changing && st.stretch === 'point_sur', 60000)
  assert(s.activeScene === 'big_sur' && s.stretch === 'point_sur', `Retry into Big Sur succeeded on point_sur (scene=${s.activeScene}, stretch=${s.stretch})`)
  assert(s.earsPlaces === 0 && s.earsRooms === 0, `ears.settle() left no stale places/rooms on Highway 1 (places=${s.earsPlaces}, rooms=${s.earsRooms})`)
  if (!s.seated) {
    await page.keyboard.press('KeyF')
    await sleep(600)
    s = await getState()
  }
  assert(s.seated === true, `Seated in Model Y on Highway 1 (seated=${s.seated})`)

  // Stretch 1 (point_sur): drive with autopilot for 8 s, measure steady frame times, sound (Bug d), and memory.
  await page.evaluate(() => { window.__heard?.splice(0) })
  await page.keyboard.press('KeyG')
  await sleep(1000)
  await sampleFrames()
  await sleep(8000)
  s = await getState()
  const roadHeard = await page.evaluate(() => {
    const f = window.__heard?.splice(0) ?? []
    return f.length ? Number((f.reduce((a, v) => a + v, 0) / f.length).toFixed(5)) : 0
  })
  assert(roadHeard > 0.0005, `Car is heard on Highway 1 (rms=${roadHeard})`)
  const f1 = await sampleFrames()
  const m1 = sampleChromeMemoryMb(profileDir)
  roadSamples.push({ stage: 'stretch_1_point_sur', stretch: s.stretch, stretches: s.stretches, drivenMetres: Number(s.drivenMetres.toFixed(1)), transferBytes, roadHeard, frames: f1, memory: m1 })
  await shoot('road-point-sur')
  assert(s.drivenMetres > 30, `Drove on point_sur (${s.drivenMetres.toFixed(1)} m)`)

  // Approach north border of point_sur -> wait for little_sur to stream in, then drive across seamlessly.
  await page.evaluate(() => window.storyDebug?.goPoint(-1386.4, -2120.0, 0))
  await sleep(1500)
  // Wait for little_sur to finish incremental streaming before crossing so crossing itself is hitch-free.
  s = await waitIdle((st) => st.visibleStretches?.includes('little_sur'), 35000)
  assert(s.visibleStretches?.includes('little_sur'), `little_sur streamed in ahead of crossing (${s.stretches})`)
  await sampleFrames()
  if (!s.itself) await page.keyboard.press('KeyG')
  s = await waitIdle((st) => st.stretch === 'little_sur', 30000)
  assert(s.stretch === 'little_sur', `Crossed seamlessly into little_sur (stretch=${s.stretch}, x=${s.x?.toFixed(1)}, z=${s.z?.toFixed(1)})`)
  await sleep(6000)
  s = await getState()
  const f2 = await sampleFrames()
  const m2 = sampleChromeMemoryMb(profileDir)
  roadSamples.push({ stage: 'stretch_2_little_sur', stretch: s.stretch, stretches: s.stretches, drivenMetres: Number(s.drivenMetres.toFixed(1)), transferBytes, frames: f2, memory: m2 })
  await shoot('road-little-sur')

  // Approach north border of little_sur -> wait for bixby to stream in, then drive across seamlessly.
  await page.evaluate(() => window.storyDebug?.goPoint(-848.0, -1740.0, 0))
  await sleep(1500)
  s = await waitIdle((st) => st.visibleStretches?.includes('bixby'), 35000)
  assert(s.visibleStretches?.includes('bixby'), `bixby streamed in ahead of crossing (${s.stretches})`)
  await sampleFrames()
  if (!s.itself) await page.keyboard.press('KeyG')
  s = await waitIdle((st) => st.stretch === 'bixby', 30000)
  assert(s.stretch === 'bixby', `Crossed seamlessly into bixby (stretch=${s.stretch}, x=${s.x?.toFixed(1)}, z=${s.z?.toFixed(1)})`)
  await sleep(5000)
  s = await getState()
  const f3 = await sampleFrames()
  const m3 = sampleChromeMemoryMb(profileDir)
  roadSamples.push({ stage: 'stretch_3_bixby_after_cross', stretch: s.stretch, stretches: s.stretches, drivenMetres: Number(s.drivenMetres.toFixed(1)), transferBytes, frames: f3, memory: m3 })
  assert(!s.stretches?.includes('point_sur'), `point_sur evicted after crossing into bixby (${s.stretches})`)
  await shoot('road-bixby')

  // Advance north of Bixby Creek Bridge (z=-1660) so little_sur also exceeds drop radius (3400 m) -> 1 stretch left.
  await page.evaluate(() => window.storyDebug?.goPoint(-66.0, -166.0, 0))
  await sleep(1000)
  await page.evaluate(() => window.storyDebug?.goPoint(187.3, -1660.0, 0))
  s = await waitIdle((st) => st.stretches?.length === 1 && st.stretches[0] === 'bixby', 15000)
  await sleep(2500)
  const f4 = await sampleFrames()
  const m4 = sampleChromeMemoryMb(profileDir)
  roadSamples.push({ stage: 'stretch_3_bixby_evicted', stretch: s.stretch, stretches: s.stretches, drivenMetres: Number(s.drivenMetres.toFixed(1)), transferBytes, frames: f4, memory: m4 })
  assert(s.stretches?.length === 1 && s.stretches[0] === 'bixby', `Only bixby remains after eviction (${s.stretches})`)

  // Bug (a): reload page while on Highway 1 (bixby) -> restores behind curtain without standing in nowhere.
  if (!recordOut) {
    await page.evaluate(() => { sessionStorage.setItem('storyKeepSave', '1'); window.storyDebug?.saveNow?.() })
    await sleep(1500)
    await page.reload({ waitUntil: 'commit' })
    await page.waitForFunction(() => window.curtain === 'open' && window.storyState?.ready === true, null, { timeout: 90000 })
    const reloaded = await getState()
    assert(reloaded?.activeScene === 'big_sur' && reloaded?.stretch === 'bixby', `Reload on Highway 1 restored big_sur/bixby (scene=${reloaded?.activeScene}, stretch=${reloaded?.stretch})`)
  }
} else if (mode === 'room') {
  await page.keyboard.press('Space')
  await page.waitForFunction(() => window.storyState.cardIndex === -1)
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
  assert(s.insides === true, `Camera renders insides layer after warm-up (insides=${s.insides})`)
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
  assert((await getState()).insides, 'The eye sees the inside of a car and of a place')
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
  const reached = new Set()
  const until = Date.now() + 210000
  while (Date.now() < until) {
    s = await getState()
    if (!s.changing && s.stretch) reached.add(s.stretch)
    if (s.previewCount >= 16 && !s.changing) break
    if (!s.changing) await page.keyboard.press('KeyN')
    await sleep(250)
  }
  s = await getState()
  assert(reached.has('point_sur') && reached.has('bixby'), `The story entered Highway 1 and reached Bixby (${[...reached]})`)
  assert(s.activeScene === 'sf', `Arrived in SF scene (${s.activeScene})`)
  assert(s.previewCount === 16, `Reached Fort Point with 16 preview stamps (${s.previewCount})`)
  // Skipping ahead is the same trip: Santa Monica to Fort Point is about 720 km, and every ten miles pay six dollars, once.
  const skipped = s.drivenMetres - drivenBeforeCuts
  assert(skipped > 600000 && skipped < 760000, `Skipping ahead counts its miles once (${(skipped / 1000).toFixed(1)} km)`)
  const paid = 600 * (Math.floor(s.drivenMetres / 16093.44) - Math.floor(drivenBeforeCuts / 16093.44))
  assert(s.cashCents - cashBeforeCuts === paid, `and its road pay once (${s.cashCents - cashBeforeCuts} for ${paid} cents)`)

  // 5b. Fort Point below the bridge, as one finds it and from four spots round it.
  assert(s.beside.includes('sf/fort-point'), `The fort and the bridge are drawn (${s.beside})`)
  await page.evaluate(() => { window.__frames = [] })
  await sleep(2500)
  await shoot('gate-arrive')
  for (const [id, at] of Object.entries({ wall: [-157.5, 5.3, -139, -279, 60, -500], fort: [-120, 9, -60, -215, 30, -160], under: [-262, 6.5, -190, -280, 90, -480], drive: [180, 6, 60, -260, 70, -480], bend: [330, 14, 260, 0, 20, -100] })) {
    await page.evaluate((v) => window.storyDebug.look(...v), at)
    await sleep(1200)
    await shoot('gate-' + id)
  }
  await page.evaluate(() => window.storyDebug.look())
  drives.push('Fort Point: ' + await frames())

  // 6. N leaves Fort Point for the hotel's street: its parcels come first.
  await page.evaluate(() => { window.__frames = [] })
  await page.keyboard.press('KeyN')
  await page.waitForFunction(() => window.storyState.activeScene === 'sf_bush' && !window.storyState.changing, null, { timeout: 90000 }).catch(() => {})
  const dark = await page.evaluate(() => Math.max(0, ...window.__frames.splice(0)))
  s = await getState()
  assert(s.activeScene === 'sf_bush' && s.previewCount === 16, `N arrives on Bush Street, not yet at the hotel (${s.activeScene}, ${s.previewCount})`)
  await sleep(4000)
  await shoot('bush-arrive')
  drives.push(`Bush Street: ${Math.round(dark)} ms behind the curtain, then ` + await page.evaluate(() => { const f = window.__frames.slice().sort((a, b) => b - a); return `longest ${f.slice(0, 5).map(Math.round)} ms of ${f.length} frames` }))
  for (const id of ['street', 'bay', 'uphill', 'downhill', 'door', 'lobby', 'desk', 'fire', 'stairs', 'room']) {
    await page.evaluate((v) => window.storyDebug?.view('sf/golden-gate', v), id)
    await sleep(700)
    await shoot('bush-' + id)
  }
  await page.evaluate(() => window.storyDebug?.view('', ''))

  // 7. Move to Golden Gate Hotel desk at 775 Bush Street, check in, verify end card (17/17) and free roam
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
const aheadStats = await page.evaluate(() => {
  const a = window.atumAhead
  if (!a) return null
  return { all: a.all, done: a.done, taken: a.taken, waited: a.waited, hurried: a.hurried, missed: a.missed }
})
if (recordOut) {
  const listJson = await page.evaluate(() => window.atumAhead?.list() ?? '[]')
  assert(JSON.parse(listJson).programs?.length > 0, 'Recorded a nonempty shader list')
  if (!errors.length) writeFileSync(recordOut, listJson)
}
const mem = sampleChromeMemoryMb(profileDir)
const scenes = logs.filter((l) => /^(SCENE|PART|STORY BOOT|DASH) /.test(l))

const report = {
  mode,
  url,
  dpr,
  readyMs,
  bytesBeforeMove: firstMoveBytes,
  totalTransferBytes: transferBytes,
  ahead: aheadStats,
  memory: mem,
  frames: frameStats,
  scenes,
  drives,
  roadSamples,
  checks,
  errors,
}
console.log(JSON.stringify(report, null, 2))

const closed = await Promise.race([context.close().then(() => true), sleep(10000).then(() => false)])
if (!closed) spawnSync('pkill', ['-9', '-f', profileDir])
server.close()
rmSync(profileDir, { recursive: true, force: true })

process.exit(errors.length ? 1 : 0)
