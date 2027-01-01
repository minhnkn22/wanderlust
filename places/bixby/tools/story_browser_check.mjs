// Playwright browser verification and measurement script for Slice 1 story web page.
// Uses its own port (default 8031) and never modifies godot/tests/browser/try.mjs.
//
// Modes:
//   --mode room    First proof: open guest room, press W to move, verify position changed.
//   --mode coast   Drive from Santa Monica onto PCH with G. Check the pier, Point Mugu and the Presidio.
//   --mode tour    The traveler screen and every stop with G, by day, at sunset and after dark: what story_record.sh records.
//   --mode story   Full story: opening cards -> door -> car -> manual drive -> Bubuey's order (single charge)
//                  -> skip ahead to Fort Point -> walk to 775 Bush St -> check in -> end card (17/17) -> free roam.
//
// Usage:
//   PLAYWRIGHT_BROWSERS_PATH=~/Wanderlust-native/tools/playwright node places/bixby/tools/story_browser_check.mjs \
//       --page ~/Wanderlust-native/work/story/page --port 8031 --mode room
//
// Use --url to test an already served copy in isolated headless Chrome.
// Add --on to start that browser on another Mac:
//   node places/bixby/tools/story_browser_check.mjs --on SSH_HOST --url http://localhost:8765/story/index.html --mode story --dpr 2

import { saveForReload } from './story_save.mjs'
import { createServer } from 'node:http'
import { execFileSync, spawn, spawnSync } from 'node:child_process'
import { existsSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'
import { brotliDecompressSync } from 'node:zlib'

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
const cold = args.includes('--cold')
const coldSeed = cold
  ? Number(arg('--cold-seed', String((((Date.now() ^ (process.pid * 2654435761)) >>> 0) % 899999) + 100001)))
  : 0
const host = arg('--on', '')
const atum = process.env.ATUM ?? join(process.env.HOME, 'anka-world')
if (!['room', 'story', 'road', 'coast', 'tour'].includes(mode)) throw new Error('Unknown mode ' + mode)
if (!arg('--url', '') && (host || !pageDir)) {
  console.error('Pass --page FOLDER or --url PAGE. A remote browser requires --url.')
  process.exit(2)
}

const FLAGS = ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--enable-precise-memory-info', '--mute-audio']
// What asks about processes asks the Mac where Chrome runs.
const run = (cmd, list) => host ? execFileSync('ssh', ['-o', 'BatchMode=yes', host, [cmd, ...list].join(' ')], { encoding: 'utf8' }) : execFileSync(cmd, list, { encoding: 'utf8' })
let server, context, url, profileDir, there
if (host) {
  url = arg('--url', '')
  profileDir = run('mktemp', ['-d', '/tmp/story-check-XXXXXX']).trim()
  if (!/^\/tmp\/story-check-\w+$/.test(profileDir)) throw new Error('No folder on ' + host)
  const chrome = "'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'"
  there = spawn('ssh', ['-o', 'BatchMode=yes', '-o', 'ExitOnForwardFailure=yes', '-L', `${port}:127.0.0.1:${port}`, host,
    `${chrome} --headless=new --remote-debugging-port=${port} --user-data-dir=${profileDir} --no-first-run --no-default-browser-check --window-size=1280,720 ${FLAGS.join(' ')} about:blank`], { stdio: 'ignore' })
  let browser
  for (let i = 0; i < 40 && !browser; i++) {
    await new Promise((r) => setTimeout(r, 500))
    browser = await chromium.connectOverCDP(`http://127.0.0.1:${port}`).catch(() => undefined)
  }
  if (!browser) { there.kill(); throw new Error('No Chrome on ' + host) }
  context = await browser.newContext({ viewport: { width: 1280, height: 720 }, deviceScaleFactor: dpr })
} else {
  url = arg('--url', '')
  if (!url) {
    const { handler } = await import(pathToFileURL(join(atum, 'tools/play/web/serve.mjs')))
    server = createServer(handler(pageDir))
    await new Promise((resolve) => server.listen(port, '127.0.0.1', resolve))
    url = `http://127.0.0.1:${port}/`
  }
  profileDir = mkdtempSync(join(tmpdir(), 'story-check-'))
  context = await chromium.launchPersistentContext(profileDir, { viewport: { width: 1280, height: 720 }, deviceScaleFactor: dpr, channel: 'chrome', headless: true, args: FLAGS })
}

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
let arrivals = null
page.on('response', (r) => {
  if (r.status() === 200) {
    if (arrivals) arrivals.push([Date.now(), r.url().split('/').slice(-3).join('/')])
    const cl = Number(r.headers()['content-length'] ?? 0)
    if (cl > 0) transferBytes += cl
  }
})

// Track cumulative MTLCompilerService CPU seconds across transient macOS XPC workers without touching com.apple.metal.
function parsePsTimeSec(s) {
  const parts = s.trim().split(':').map(Number)
  if (parts.some(Number.isNaN)) return 0
  if (parts.length === 2) return parts[0] * 60 + parts[1]
  if (parts.length === 3) return parts[0] * 3600 + parts[1] * 60 + parts[2]
  return 0
}
const mtlBase = new Map()
const mtlPeak = new Map()
const sampleMtl = (isInit = false) => {
  try {
    const raw = run('ps', ['-axo', 'pid=,time=,comm='])
    for (const line of raw.split('\n')) {
      if (!line.includes('MTLCompilerService')) continue
      const m = line.trim().match(/^(\d+)\s+([\d:.]+)\s+(.*)$/)
      if (!m) continue
      const pid = Number(m[1])
      const sec = parsePsTimeSec(m[2])
      if (isInit) mtlBase.set(pid, sec)
      const prev = mtlPeak.get(pid) ?? 0
      if (sec > prev) mtlPeak.set(pid, sec)
    }
  } catch {}
}
const mtlCpuSec = () => {
  sampleMtl(false)
  let sum = 0
  for (const [pid, peak] of mtlPeak) {
    sum += Math.max(0, peak - (mtlBase.get(pid) ?? 0))
  }
  return Number(sum.toFixed(2))
}
sampleMtl(true)
const mtlTimer = setInterval(() => sampleMtl(false), 400)
const mtlPhases = {}
let mtlPrev = 0
const markMtlPhase = (name) => {
  const now = mtlCpuSec()
  mtlPhases[name] = Number((now - mtlPrev).toFixed(2))
  mtlPrev = now
}

await page.addInitScript(({ rec, seed }) => {
  if (rec) window.atumAheadRecord = true
  // First-visit simulation (--cold): salt every vertex and color fragment shader AFTER ahead.js & renderer.js
  // have seen the original source, so ahead.js matching is unchanged while Metal's pipeline/library cache misses.
  if (seed > 0) {
    const salt = (seed * 1e-9).toFixed(9)
    const proto = WebGL2RenderingContext.prototype
    const origCreateShader = proto.createShader
    const origShaderSource = proto.shaderSource
    const kinds = new WeakMap()
    const stats = window.__coldStats = { seed, salt, vsSalted: 0, fsSalted: 0, skipped: 0 }
    proto.createShader = function (kind) {
      const sh = origCreateShader.call(this, kind)
      if (sh) kinds.set(sh, kind)
      return sh
    }
    proto.shaderSource = function (shader, text) {
      if (typeof text === 'string' && (text.match(/\bvoid\s+main\s*\(\s*\)\s*\{/g) ?? []).length === 1) {
        const k = kinds.get(shader)
        if (k === 35633 && text.includes('gl_Position')) {
          text = text.replace(/\bvoid\s+main\s*\(\s*\)\s*\{/, 'void _cold_main() {') +
            `\nvoid main() { _cold_main(); if (gl_Position.w < -1.0e35) gl_Position.w += ${salt}; }\n`
          stats.vsSalted++
        } else if (k === 35632 && /\bout\s+(?:highp\s+|mediump\s+|lowp\s+)?vec4\s+frag_color\s*;/.test(text)) {
          text = text.replace(/\bvoid\s+main\s*\(\s*\)\s*\{/, 'void _cold_main() {') +
            `\nvoid main() { _cold_main();\n#if !defined(MODE_RENDER_DEPTH) && !defined(RENDER_MATERIAL) && !defined(RENDER_MOTION_VECTORS)\nif (gl_FragCoord.w < -1.0e35) frag_color.a += ${salt};\n#endif\n}\n`
          stats.fsSalted++
        } else {
          stats.skipped++
        }
      }
      return origShaderSource.call(this, shader, text)
    }
  }
  if (!sessionStorage.getItem('storyKeepSave')) {
    try { localStorage.removeItem('atumAheadPlace') } catch {}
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
  // What the story passed through, noted by the page itself: over a slow line whoever asks from outside comes too late.
  const past = window.__past = []
  let last = 0
  const tick = (t) => {
    if (last) window.__frames.push(t - last)
    const s = window.curtain === 'open' && window.storyState?.ready ? window.storyState : null
    const was = past.at(-1)
    if (s && ['cardIndex', 'crossing', 'seated', 'changing'].some((k) => s[k] !== was?.[k])) past.push({ t, cardIndex: s.cardIndex, crossing: s.crossing, seated: s.seated, changing: s.changing })
    last = t
    requestAnimationFrame(tick)
  }
  requestAnimationFrame(tick)
}, { rec: Boolean(recordOut), seed: coldSeed })

if (mode === 'coast') {
  const coast = new URL(url)
  coast.searchParams.set('drive', 'coast')
  url = coast.href
}
// The opening film has a test of its own, tests/web_layer.mjs.
const plain = new URL(url)
plain.searchParams.set('nofilm', '')
url = plain.href
const tStart = Date.now()
await page.goto(url, { waitUntil: 'commit' })
await page.waitForFunction(() => window.curtain === 'open' && window.storyState?.ready === true, null, {
  timeout: 180000,
})
const readyMs = Date.now() - tStart
markMtlPhase('boot')
firstMoveBytes = transferBytes
// Reset frame samples once the first card is visible so post-start frame times exclude boot.
await page.evaluate(() => { window.__frames = [] })

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
const getState = () => page.evaluate(() => window.storyState ?? null)
const getPast = (from = 0) => page.evaluate((n) => window.__past.slice(n), from)

function footprintMb(pid) {
  try {
    const out = run('footprint', ['-p', String(pid)])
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
    const raw = run('ps', ['-axo', 'pid=,rss=,command='])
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
let aheadBefore = null
const roadSamples = []
const assert = (ok, msg) => {
  checks.push({ ok: Boolean(ok), msg })
  if (!ok) errors.push('ASSERT FAILED: ' + msg)
}

const saved = async () => {
  const result = await page.evaluate(saveForReload, 30000)
  assert(result.ok, result.message)
  return result.ok
}

// Past the title cards, and past the screen where one chooses who travels.
const begin = async (choose = async () => {}) => {
  for (let i = 0; i < 6 && !(await page.$('.wl-trav-go')); i++) {
    await page.keyboard.press('Enter')
    await sleep(600)
  }
  await page.waitForSelector('.wl-trav-go', { timeout: 20000 })
  await sleep(1500)
  await choose()
  await page.click('.wl-trav-go')
  await page.waitForFunction(() => window.storyState.cardIndex === -1 && !document.querySelector('.wl-trav-go'), null, { timeout: 20000 })
  await page.focus('#canvas')
  await sleep(1200)
}

if (mode === 'tour') {
  const cmd = (value) => page.evaluate((value) => window.__storyCmds.push(value), value)
  const still = () => page.waitForFunction(() => window.storyState.ready && !window.storyState.changing, null, { timeout: 120000 })
  const auto = async (on) => { if (Boolean((await getState()).autopilot) !== on) await page.keyboard.press('KeyG') }
  const sky = async () => {
    for (const hour of [18.3, 20.6, 10]) {
      await cmd('hour:' + hour)
      await sleep(3000)
    }
  }
  // Every face has its own pictures, and the clothes have their own shaders.
  await begin(async () => {
    for (const figure of await page.$$('.wl-trav-who:not(.wl-trav-face)')) {
      await figure.click()
      await sleep(3500)
      for (const face of await page.$$('.wl-trav-face')) {
        await face.click()
        await sleep(3000)
      }
    }
  })
  await auto(true)
  await page.waitForFunction(() => window.storyState.seated, null, { timeout: 90000 })
  assert(true, 'G goes from the bed to the car')
  await sleep(12000)
  await sky()
  for (let i = 0; i < 4; i++) {
    await page.keyboard.press('KeyC')
    await sleep(1500)
  }
  await auto(false)
  const journey = JSON.parse(readFileSync(new URL('../game/data/journey.json', import.meta.url), 'utf8'))
  for (const { id } of journey.stops.slice(1)) {
    // N rides ahead, but not past breakfast.
    if (id === 'berkeley') await cmd('anchor:sm/bubueys:bay')
    else await page.keyboard.press('KeyN')
    await sleep(2500)
    await still()
    await sleep(2500)
    await auto(true)
    if (id === 'berkeley') await page.waitForFunction(() => /^incline/.test(window.storyState.nextStep), null, { timeout: 120000 })
    // The hotel is played on foot and takes longer than a look from the road.
    await sleep(id === 'bush' ? 45000 : id === 'berkeley' ? 10000 : 24000)
    await sky()
    const at = await getState()
    assert(at.ready, `${id}: ${at.activeScene} ${at.stretch}, ${at.seated ? 'in the car' : 'on foot'}`)
    if (shotDir) await page.screenshot({ path: join(shotDir, `tour-${id}.png`) })
    await still()
    await auto(false)
  }
} else if (mode === 'coast') {
  // Drive the first chapter change using only the controls. Debug camera
  // cuts for shader recording and comparative views come afterwards.
  const snap = async (name) => {
    if (shotDir) await page.screenshot({ path: join(shotDir, name + '.png') })
  }
  const cmd = (value) => page.evaluate((value) => window.__storyCmds.push(value), value)
  // The old shadow boundary stayed on the same screen row as the car moved.
  // Compare adjacent rows in the hood camera's lane patch, at CSS resolution.
  const laneEdge = async () => {
    const clip = { x: 631, y: 368, width: 138, height: 95 }
    const png = await page.screenshot({ clip, scale: 'css' })
    return page.evaluate(async src => {
      const image = new Image()
      image.src = src
      await image.decode()
      const { width, height } = image
      const canvas = new OffscreenCanvas(width, height)
      const ctx = canvas.getContext('2d')
      ctx.drawImage(image, 0, 0)
      const { data } = ctx.getImageData(0, 0, width, height)
      const luma = i => .2126 * data[i] + .7152 * data[i + 1] + .0722 * data[i + 2]
      let worst = 0
      for (let y = 1; y < height; y++) {
        let delta = 0
        for (let x = 0; x < width; x++) {
          const i = 4 * (y * width + x)
          delta += Math.abs(luma(i) - luma(i - 4 * width))
        }
        worst = Math.max(worst, delta / width)
      }
      return Math.round(worst * 10) / 10
    }, 'data:image/png;base64,' + png.toString('base64'))
  }
  const arrive = async (area, stretch = '') => {
    await page.waitForFunction(([area, id]) => {
      const s = window.storyState
      return s.ready && !s.changing && s.activeScene === area && (!id || s.stretch === id)
    }, [area, stretch], { timeout: 150000 })
  }
  const start = await getState()
  assert(start.activeScene === 'sm' && start.seated && start.previewCount === 3, 'Drive starts on the California Incline')
  assert(start.view === 'hood' && start.drivenMetres === 0, 'No miles credited before starting')
  await snap('coast-incline')
  await page.keyboard.press('KeyU')
  await page.waitForFunction(() => window.storyState.wordsHidden, null, { timeout: 8000 })
  await page.keyboard.press('KeyG')
  await page.waitForFunction(() => window.storyState.itself, null, { timeout: 12000 })
  await arrive('south', 'south_000')
  const joined = await getState()
  assert(joined.previewCount === 4 && joined.seated && joined.itself && joined.direction === 1,
    'Down the incline and onto the right side of the northbound road with assist')
  assert(joined.drivenMetres > 650 && joined.drivenMetres < 920, 'No cut at the coast, ' + Math.round(joined.drivenMetres) + ' m')
  assert(joined.wordsHidden, 'The coast stays clear of panels after driving out of town')
  await page.waitForFunction(() => window.storyState.station > 180, null, { timeout: 45000 })
  await snap('coast-road')
  await page.keyboard.down('Space')
  await page.waitForFunction(() => !window.storyState.itself && window.storyState.speed < 0.2, null, { timeout: 20000 })
  await page.keyboard.up('Space')
  assert(!(await getState()).itself, 'Brake returns control to the driver')
  const journey = JSON.parse(readFileSync(join(process.cwd(), 'places/bixby/game/data/journey.json'), 'utf8'))
  const malibu = journey.drives.malibu
  await cmd('stretch:' + [malibu.stretch, malibu.at[0], malibu.at[2]].join(':'))
  await arrive(malibu.scene, malibu.stretch)
  assert(!(await getState()).wordsHidden, 'A deliberate jump restores the guide')
  await cmd('plain:1')
  await cmd('hour:' + malibu.hour)
  await sleep(2400)
  const pier = await getState()
  assert(pier.seated && Math.abs(pier.station - 16195) < 5, 'Approach to the pier in road metres')
  await snap('coast-malibu-day')
  await cmd('hour:18.5')
  await sleep(2300)
  await snap('coast-malibu-sunset')
  await cmd('hour:20.5')
  await sleep(3200)
  await snap('coast-malibu-night')
  const headland = journey.drives.mugu
  await cmd('stretch:' + [headland.stretch, headland.at[0], headland.at[2]].join(':'))
  await arrive(headland.scene, headland.stretch)
  await cmd('hour:' + headland.hour)
  await sleep(3600)
  const atRock = await getState()
  assert(atRock.seated && Math.abs(atRock.station - 54312) < 5, 'Sunset approach to Point Mugu')
  await snap('coast-mugu')
  const approachEdge = await laneEdge()
  await page.keyboard.press('KeyG')
  await page.waitForFunction(() => window.storyState.station >= 54425, null, { timeout: 55000 })
  const movingEdge = await laneEdge()
  assert(approachEdge < 35 && movingEdge < 35,
    `No horizontal shadow cut at Point Mugu (lane deltas ${approachEdge} and ${movingEdge})`)
  await page.waitForFunction(() => window.storyState.station >= 54800, null, { timeout: 105000 })
  const pastRock = await getState()
  assert(pastRock.itself && pastRock.stretch === headland.stretch && pastRock.drivenMetres - atRock.drivenMetres > 475,
    'Drive between the two rock faces without riding ahead')
  await page.keyboard.down('Space')
  await page.waitForFunction(() => !window.storyState.itself && window.storyState.speed < .2, null, { timeout: 20000 })
  await page.keyboard.up('Space')
  await page.evaluate(() => window.storyDebug.jumpScene('city'))
  await arrive('city')
  await cmd('hour:18.4')
  await sleep(2500)
  assert((await getState()).stretch === 'city_lincoln', 'The Presidio has its own streamed road')
  await snap('coast-city')
  await cmd('hour:21.55')
  await sleep(2500)
  await snap('coast-city-night')
  await cmd('plain:0')
  markMtlPhase('coast')
} else if (mode === 'road') {
  // Visit all Highway 1 stretches in the page (all 15 on the full page, or 3 on a short checkout) south->north,
  // looking at McWay Falls, bridges, and houses wherever a stretch has them so shader recording is complete (< 3 min).
  const shoot = async (name) => { if (shotDir) await page.screenshot({ path: `${shotDir}/${name}.png` }) }
  const readJsonMaybeBr = (p) => {
    if (existsSync(p)) return JSON.parse(readFileSync(p, 'utf8'))
    if (existsSync(p + '.br')) return JSON.parse(brotliDecompressSync(readFileSync(p + '.br')).toString('utf8'))
    return null
  }
  const roadJsonCandidates = [
    join(process.cwd(), 'places/bixby/game/data/road.json'),
    join(process.env.HOME, 'wanderlust/places/bixby/game/data/road.json'),
  ]
  const roadJsonPath = roadJsonCandidates.find((p) => existsSync(p))
  const roadRows = roadJsonPath ? JSON.parse(readFileSync(roadJsonPath, 'utf8')) : []
  const stretchRoots = [
    join(pageDir, 'parts/data/stretches'),
    join(process.cwd(), 'places/bixby/game/data/stretches'),
    join(process.env.HOME, 'wanderlust/places/bixby/game/data/stretches'),
  ]
  const pageStretchesDir = join(pageDir, 'parts/data/stretches')
  // A published page keeps its parts in folders named by what is in them; versions.json says which are the road's.
  const parts = !arg('--url', '') ? {} : await page.evaluate((at) => fetch(at).then((r) => r.json()).then((v) => v[0].parts, () => ({})), new URL('versions.json', url).href) ?? {}
  const availableRows = roadRows.filter((r) => existsSync(join(pageStretchesDir, r.id)) || parts[`data/stretches/${r.id}/`])
  const orderedRows = (availableRows.length ? availableRows : roadRows.slice(0, 3)).slice().reverse() // south -> north (plaskett -> bixby)
  const firstStretchId = orderedRows[0]?.id ?? 'plaskett'

  const stretchTargets = (row) => {
    const sid = row.id
    const own = row.own ?? [-1500, -1500, 1500, 1500]
    const dir = stretchRoots.map((r) => join(r, sid)).find((d) => existsSync(d))
    const out = { start: [0, 0], looks: [] }
    if (!dir) return out
    const net = readJsonMaybeBr(join(dir, 'town/network.json'))
    if (net?.lanes?.length) {
      // Pick a point near the middle of a primary Highway 1 lane inside own.
      let pick = null
      for (const ln of net.lanes) {
        const pts = ln.points ?? []
        if (pts.length < 6) continue
        const mid = (Math.floor(pts.length / 6)) * 3
        const x = pts[mid], z = pts[mid + 2]
        if (x >= own[0] + 100 && x <= own[2] - 100 && z >= own[1] + 100 && z <= own[3] - 100) {
          if (ln.kind === 'primary' || !pick) {
            pick = [x, z]
            if (ln.kind === 'primary') break
          }
        }
      }
      if (pick) out.start = pick
    }
    const falls = readJsonMaybeBr(join(dir, 'falls.json'))
    const fList = Array.isArray(falls) ? falls : (falls?.falls ?? [])
    for (const f of fList) {
      const p0 = f?.path?.[0]
      if (p0?.length >= 3) {
        out.looks.push({ kind: 'falls', name: f.id ?? 'falls', x: p0[0], z: p0[2], dist: 55, height: 22, ms: 900 })
      }
    }
    const bdir = join(dir, 'bridges')
    if (existsSync(bdir)) {
      const names = readdirSync(bdir).filter((n) => !n.startsWith('.') && existsSync(join(bdir, n))).sort()
      // Look at every named landmark bridge (non-"way_") plus up to 1 generic "way_" bridge per stretch.
      let genericSeen = 0
      for (const bn of names) {
        const isGeneric = bn.startsWith('way_')
        if (isGeneric && genericSeen >= 1) continue
        const bj = readJsonMaybeBr(join(bdir, bn, 'bridge.json'))
        const walls = bj?.walls ?? []
        if (!walls.length) continue
        let sx = 0, sz = 0, cnt = 0
        for (const w of walls) {
          if (w.length >= 4) { sx += (w[0] + w[2]) * 0.5; sz += (w[1] + w[3]) * 0.5; cnt++ }
        }
        if (cnt > 0) {
          if (isGeneric) genericSeen++
          out.looks.push({ kind: 'bridge', name: bn, x: sx / cnt, z: sz / cnt, dist: 65, height: 26, ms: 550 })
        }
      }
    }
    const houses = readJsonMaybeBr(join(dir, 'houses/houses.json'))
    const hList = Array.isArray(houses) ? houses : (houses?.houses ?? [])
    if (hList.length) {
      // Pick the house closest to the stretch's Highway 1 start point inside own.
      let best = null, bestD = Infinity
      for (const h of hList) {
        const at = h?.at
        if (!at || at.length < 2) continue
        if (at[0] < own[0] || at[0] > own[2] || at[1] < own[1] || at[1] > own[3]) continue
        const d = Math.hypot(at[0] - out.start[0], at[1] - out.start[1])
        if (d < bestD) { bestD = d; best = at }
      }
      if (best) out.looks.push({ kind: 'house', name: 'house', x: best[0], z: best[1], dist: 38, height: 14, ms: 500 })
    }
    if (sid === 'bixby') {
      out.looks.push({ kind: 'overlook', name: 'bixby_overlook', x: -66.0, z: -166.0, dist: 32, height: 12, ms: 600 })
    }
    return out
  }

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
      await sleep(200)
    }
    return await getState()
  }

  // Skip intro cards, verify insides mask restored after warm-up, then test offline resilience (Bug b) before entering Big Sur.
  await begin()
  await sleep(300)
  let s = await getState()
  assert(s.insides === true, `Camera renders insides layer after warm-up (insides=${s.insides})`)

  if (!recordOut) {
    const folders = Object.keys(parts).filter((k) => k.startsWith('data/stretches/')).map((k) => `/${parts[k]}/`)
    const roadFiles = (url) => url.pathname.includes('/parts/data/stretches/') || folders.some((f) => url.pathname.includes(f))
    const scans = Object.keys(parts).filter(k => k.startsWith('assets/road_scans/')).map(k => `/${parts[k]}/`)
    let textures = 0, denied = 0
    const countScans = request => {
      const path = new URL(request.url()).pathname
      if (path.includes('/parts/assets/road_scans/') || scans.some(f => path.includes(f))) textures++
    }
    page.on('request', countScans)
    const blockRoad = route => {
      denied++
      return route.abort()
    }
    heldBack = true
    await page.route(roadFiles, blockRoad)
    const before = (await getPast()).length, began = Date.now()
    arrivals = []
    await page.evaluate(() => window.storyDebug?.jumpScene('big_sur'))
    await waitIdle((st) => st?.changing, 5000)
    s = await waitIdle((st) => st && !st.changing, 40000)
    const since = await getPast(before), from = since.find((v) => v.changing), to = since.find((v) => from && v.t > from.t && !v.changing)
    const dark = from && to ? Math.round(to.t - from.t) : null
    // The game gives a line 8 s (NO_LINE) from the last thing that came, which may be a file of the town asked for before the jump; then the curtain.
    const seen = Date.now(), last = arrivals.at(-1), quiet = last ? Math.min(dark, seen - last[0]) : dark
    console.error(`without a line: told after ${dark} ms, ${quiet} ms after the last of ${arrivals.length} files (${arrivals.slice(-3).map(([t, f]) => `${f} ${t - began}`).join(', ')})`)
    arrivals = null
    page.off('request', countScans)
    assert(denied > 0 && textures === 0, `Missing stretch refused ${denied} requests before road textures (${textures} requested)`)
    assert(!s.changing && dark !== null && quiet < 12000 && dark < 20000, `Without a line the player is told soon (${dark} ms, ${quiet} after the last file)`)
    assert(s.activeScene === 'sm' && s.drawn?.includes('sm/dewey'), `Offline road failure kept player in sm with room drawn (scene=${s.activeScene}, drawn=${s.drawn})`)
    assert(String(s.notice || '').includes('Could not load Highway 1'), `Offline road failure showed plain notice (${s.notice})`)
    await page.unroute(roadFiles, blockRoad)
    heldBack = false
  }
  await page.evaluate(() => { window.storyDebug?.jumpScene('big_sur') })
  s = await waitIdle((st) => st?.activeScene === 'big_sur' && !st.changing && st.stretch === firstStretchId, 60000)
  assert(s.activeScene === 'big_sur' && s.stretch === firstStretchId, `Retry into Big Sur succeeded on ${firstStretchId} (scene=${s.activeScene}, stretch=${s.stretch})`)
  assert(s.earsPlaces === 0 && s.earsRooms === 0, `ears.settle() left no stale places/rooms on Highway 1 (places=${s.earsPlaces}, rooms=${s.earsRooms})`)
  if (!s.seated) {
    await page.keyboard.press('KeyF')
    await sleep(6500)
    s = await getState()
  }
  assert(s.seated === true, `Seated in Model Y on Highway 1 (seated=${s.seated})`)

  // Stretch 1: short autopilot drive to verify road sound and movement.
  await page.evaluate(() => { window.__heard?.splice(0) })
  await page.keyboard.press('KeyG')
  await sleep(600)
  await sampleFrames()
  const driveDeadline = Date.now() + (recordOut ? 8000 : 10000)
  while (Date.now() < driveDeadline) {
    await sleep(500)
    s = await getState()
    if (s.drivenMetres > 20) break
  }
  s = await getState()
  const roadHeard = await page.evaluate(() => {
    const f = window.__heard?.splice(0) ?? []
    return f.length ? Number((f.reduce((a, v) => a + v, 0) / f.length).toFixed(5)) : 0
  })
  assert(roadHeard > 0.0005, `Car is heard on Highway 1 (rms=${roadHeard})`)
  assert(s.drivenMetres > 15, `Drove on ${firstStretchId} (${s.drivenMetres.toFixed(1)} m)`)
  // Release autopilot before touring all stretches.
  if (s.itself) { await page.keyboard.press('KeyG'); await sleep(200) }

  // Tour every stretch south -> north, looking at falls, bridges, and houses wherever present.
  const visitedStretches = []
  let lookedFalls = 0, lookedBridges = 0, lookedHouses = 0
  for (const row of orderedRows) {
    const sid = row.id
    const tgt = stretchTargets(row)
    if (s.stretch !== sid) {
      await page.evaluate(([id, x, z]) => window.storyDebug?.goStretch(id, x, z), [sid, tgt.start[0], tgt.start[1]])
      await waitIdle((st) => st?.changing, 2500)
      s = await waitIdle((st) => st && !st.changing && st.stretch === sid && st.visibleStretches?.includes(sid), 45000)
    }
    assert(s.stretch === sid, `Loaded stretch ${sid} (got ${s.stretch})`)
    visitedStretches.push(sid)
    for (const lk of tgt.looks) {
      await page.evaluate(([x, z, d, h]) => window.storyDebug?.lookAt(x, z, d, h), [lk.x, lk.z, lk.dist, lk.height])
      await sleep(lk.ms)
      if (lk.kind === 'falls') { lookedFalls++; await shoot('road-mcway-falls') }
      else if (lk.kind === 'bridge') lookedBridges++
      else if (lk.kind === 'house') lookedHouses++
    }
    await page.evaluate(() => window.storyDebug?.look())
    await sleep(150)
    if (sid === 'point_sur' || sid === 'little_sur' || sid === 'bixby') {
      await shoot(`road-${sid.replace(/_/g, '-')}`)
    }
    // Sample memory/frames on first, middle (mcway), and final (bixby) stretches.
    if (sid === firstStretchId || sid === 'mcway' || sid === 'bixby') {
      const f = await sampleFrames()
      const m = sampleChromeMemoryMb(profileDir)
      roadSamples.push({ stage: `stretch_${sid}`, stretch: s.stretch, stretches: s.stretches, drivenMetres: Number(s.drivenMetres.toFixed(1)), transferBytes, frames: f, memory: m })
    }
  }
  assert(visitedStretches.length === orderedRows.length, `Visited all ${orderedRows.length} stretches (${visitedStretches.length})`)
  if (orderedRows.some((r) => r.id === 'mcway')) {
    assert(lookedFalls >= 1, `Looked at McWay Falls (${lookedFalls})`)
  }
  assert(lookedBridges >= 1 && lookedHouses >= 1, `Looked at bridges (${lookedBridges}) and houses (${lookedHouses})`)

  // Seamless crossing check from little_sur -> bixby + eviction check (and reload restore when not recording).
  if (orderedRows.some((r) => r.id === 'little_sur') && orderedRows.some((r) => r.id === 'bixby')) {
    await page.evaluate(() => window.storyDebug?.goStretch('little_sur', -848.0, -1740.0))
    await waitIdle((st) => st?.changing, 2500)
    s = await waitIdle((st) => st && !st.changing && st.stretch === 'little_sur', 45000)
    s = await waitIdle((st) => st.visibleStretches?.includes('bixby'), 35000)
    assert(s.visibleStretches?.includes('bixby'), `bixby streamed in ahead of crossing (${s.stretches})`)
    await sampleFrames()
    if (!s.itself) await page.keyboard.press('KeyG')
    s = await waitIdle((st) => st.stretch === 'bixby', 30000)
    assert(s.stretch === 'bixby', `Crossed seamlessly into bixby (stretch=${s.stretch}, x=${s.x?.toFixed(1)}, z=${s.z?.toFixed(1)})`)
    await sleep(3000)
    const fc = await sampleFrames()
    const mc = sampleChromeMemoryMb(profileDir)
    roadSamples.push({ stage: 'cross_little_sur_to_bixby', stretch: s.stretch, stretches: s.stretches, drivenMetres: Number(s.drivenMetres.toFixed(1)), transferBytes, frames: fc, memory: mc })
    if (s.itself) { await page.keyboard.press('KeyG'); await sleep(200) }
    await page.evaluate(() => window.storyDebug?.goPoint(187.3, -1660.0, 0))
    s = await waitIdle((st) => st.stretches?.length === 1 && st.stretches[0] === 'bixby', 15000)
    assert(s.stretches?.length === 1 && s.stretches[0] === 'bixby', `Only bixby remains after eviction (${s.stretches})`)
    if (recordOut) {
      await page.evaluate(() => window.storyDebug?.setHour(20.5))
      await sleep(1500)
      await page.evaluate(() => window.storyDebug?.setHour(10.0))
      await sleep(300)
    }
  }

  if (!recordOut && await saved()) {
    await page.reload({ waitUntil: 'commit' })
    await page.waitForFunction(() => window.curtain === 'open' && window.storyState?.ready === true, null, { timeout: 90000 })
    const reloaded = await getState()
    assert(reloaded?.activeScene === 'big_sur' && reloaded?.stretch === 'bixby', `Reload on Highway 1 restored big_sur/bixby (scene=${reloaded?.activeScene}, stretch=${reloaded?.stretch})`)
  }
} else if (mode === 'room') {
  await begin()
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
  const first = (await getPast())[0]
  assert(first?.cardIndex === 0, `Starts on opening card 1 (index 0), got ${first?.cardIndex}`)
  assert(s.previewCount === 1, `Starts with 1 preview flag (dewey), got ${s.previewCount}`)
  await begin()
  s = await getState()
  assert(s.cardIndex === -1, `Opening cards closed, got ${s.cardIndex}`)

  // 2. From the bed through the shared room, past the host and along the corridor to the car.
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
  // G knows the way through the house and along the corridor. The wheel is ours again beside the car.
  await page.keyboard.press('KeyG')
  await page.waitForFunction(() => window.storyState.doorOpen, null, { timeout: 20000 })
  await page.waitForFunction(() => window.storyState.besideCar, null, { timeout: 60000 })
  await page.keyboard.press('KeyG')
  await sleep(250)
  await shoot('dewey-forecourt')
  s = await getState()
  assert(s.besideCar, 'On the forecourt beside the parked car')
  assert(s.view === 'shoulder' && s.who === 'pf', `Somebody is there, seen over the shoulder (view=${s.view}, who=${s.who})`)
  await page.keyboard.down('ArrowLeft')
  await sleep(1300)
  await page.keyboard.up('ArrowLeft')
  await shoot('dewey-traveller')
  await page.keyboard.press('Digit8')
  // The second traveller arrives in a streamed parcel on the first switch.
  await page.waitForFunction(() => window.storyState.who === 'pm', null, { timeout: 15000 })
  await shoot('dewey-traveller-2')
  assert((await getState()).who === 'pm', '8 lets the other one take the trip')
  await page.keyboard.press('Digit8')
  await page.waitForFunction(() => window.storyState.who === 'pf', null, { timeout: 15000 })
  await page.keyboard.press('KeyC')
  await sleep(400)
  assert((await getState()).view === 'eyes', 'C looks out of their eyes')
  await page.keyboard.press('KeyC')
  await sleep(400)
  assert((await getState()).insides, 'The eye sees the inside of a car and of a place')
  await listen('steps')
  const walked = (await getPast()).length
  await page.keyboard.press('KeyF')
  await page.waitForFunction(() => window.storyState.seated, null, { timeout: 15000 })
  // Seen getting in, not set into the seat.
  // The page notes a frame after the game says so.
  await page.waitForFunction((n) => window.__past.slice(n).some((v) => v.crossing === 'in'), walked, { timeout: 2000 }).catch(() => {})
  const boarded = (await getPast(walked)).map((v) => v.crossing)
  assert(boarded.includes('in'), `Somebody gets in through the door (${boarded.join(' > ')})`)
  await sleep(700)
  await shoot('dewey-boarding')
  await sleep(2500)
  s = await getState()
  assert(s.crossing === '', `Through the door by now (${s.crossing})`)
  assert(s.seated === true, `Entered car, got seated=${s.seated} at x=${s.x}, z=${s.z}`)
  console.error('room and forecourt:', await frames())
  markMtlPhase('room_forecourt')

  // 3. Off the forecourt by hand, then the car drives itself along the real street for a while.
  const seen = []
  for (let i = 0; i < 4; i++) {
    await page.keyboard.press('KeyC')
    await sleep(600)
    seen.push((await getState()).view)
    await shoot(`dewey-view-${seen.at(-1)}`)
  }
  assert(seen.join() === 'wide,hood,seat,chase', `C goes through the four views of the car (${seen})`)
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
  // Out of the drive to the left, to 23rd Street: x falls from 432. To the right it goes round the island and is back at 452 by now.
  assert(s.x < 415, `It left the drive the short way (x=${s.x?.toFixed(0)})`)
  assert(s.drivenMetres > setOff + 90 && s.itself, `It gets on (${(s.drivenMetres - setOff).toFixed(0)} m in 32 s)`)
  markMtlPhase('dewey_drive')

  // When recording programs.json, capture dusk/night additive lighting shaders under the 'evening' occasion without affecting daytime checks.
  if (recordOut) {
    await page.evaluate(() => window.storyDebug.setHour(20.5))
    await sleep(2500)
    await page.evaluate(() => window.storyDebug.setHour(9.0))
    await sleep(400)
  }

  // The houses and gardens of the first streets, along the road and to its sides.
  for (const [name, at] of Object.entries({
    '0250-on': [316.74, 18.48, 1175.06, 288.01, 18.98, 1134.13],
    '0250-left': [316.74, 18.48, 1175.06, 275.81, 18.98, 1203.78],
    '0500-on': [172.99, 35.19, 970.37, 140.68, 35.69, 932.21],
    '0500-right': [172.99, 35.19, 970.37, 211.15, 35.69, 938.06],
    // By metres of the way from here on (tests/streets_route.json), two for each parcel of houses: sm_homes_2 …
    '0620-on': [48.31, 42.46, 795.81, 19.17, 42.96, 755.18],
    '0780-left': [-39.7, 45.36, 662.92, -89.2, 45.86, 669.94],
    '0960-on': [18.28, 46.86, 534.56, 55.21, 46.86, 508.85],
    '1120-left': [150.25, 47.38, 444.42, 121.65, 47.08, 403.4],
    '1300-on': [298.61, 48.38, 343.89, 335.9, 48.9, 318.71],
    '1520-shops': [472.28, 49.81, 214.24, 452.48, 50.2, 176.6],
    '1880-on': [270.99, 51.65, -80.82, 245.44, 52.15, -117.79],
    '2040-on': [179.14, 53.42, -211.75, 153.19, 54.03, -248.51],
    '2240-on': [61.67, 54.48, -373.66, 30.01, 55.17, -405.62],
    '2440-on': [-78.56, 52.15, -516.22, -109.53, 51.26, -548.83],
    '2650-on': [-225.37, 47.94, -666.28, -257.14, 48.56, -698.13],
    '3150-on': [-358.7, 48.42, -1077.53, -326.43, 49.07, -1108.82],
  })) {
    await page.evaluate((v) => window.storyDebug.look(...v), at)
    await sleep(3000)
    await shoot('town-' + name)
  }
  await page.evaluate(() => window.storyDebug.look())
  await sleep(1500)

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
  await sleep(1500)   // Four times a second one hears how loud it is: a round without pictures left no time for one.
  await listen('café')
  assert(loud.steps > 0.0003 && loud.drive > 0.0005 && loud['café'] > 0.0001, `One hears it (${JSON.stringify(loud)})`)
  const light = await page.evaluate(() => window.atumRenderer)
  assert(light?.light > 10 && light.strange === 0, `Sun and sky are one light (${JSON.stringify(light)})`)
  const cashBefore = (await getState()).cashCents
  await page.keyboard.press('KeyQ')
  await sleep(300)
  s = await getState()
  assert(s.previewCount === 2, `Payment logged at the counter (previewCount=${s.previewCount})`)
  assert(s.cashCents === cashBefore - 2013, `Charged $20.13 once (before=${cashBefore}, after=${s.cashCents})`)

  // Repeat press E: must NOT charge again
  await page.keyboard.press('KeyE')
  await sleep(300)
  s = await getState()
  assert(s.cashCents === cashBefore - 2013, `No duplicate charge on repeat order (cash=${s.cashCents})`)
  await page.evaluate(() => window.storyDebug.walkToAnchor('sm/bubueys', 'seat'))
  await sleep(450)
  await page.keyboard.press('KeyE')
  await sleep(450)
  s = await getState()
  assert(s.nextStep === 'berkeley/eat', 'Sitting leaves the meal to enjoy')
  assert(s.hands?.seated_at_table, 'A seat at the picnic table')
  await page.keyboard.press('Digit3')
  await sleep(800)
  assert(!(await getState()).hands.ate, 'The bite has yet to reach the mouth')
  await sleep(750)
  await shoot('court-bite')
  await sleep(1800)
  await page.keyboard.press('Digit4')
  await sleep(1550)
  await shoot('court-coffee')
  await sleep(1850)
  s = await getState()
  assert(s.nextStop === 'incline', 'Breakfast leaves the Incline ahead')
  assert(s.hands.ate && s.hands.sipped, 'The two portions reach the player')
  await page.keyboard.press('KeyE')
  await sleep(400)
  assert(!(await getState()).hands.seated_at_table, 'Stand and take the cup')
  markMtlPhase('town_bubueys')

  // 4b. On to the sea: Olympic Boulevard, 14th Street, the boulevard and Ocean Avenue as whoever drives there finds them.
  await page.evaluate(() => { window.__frames = [] })
  for (const [name, at] of Object.entries({
    olympic: [-959.4, 48.9, -757.24, -1004.4, 49.7, -735.5],
    colorado: [-1640.02, 37.5, -60.92, -1675.2, 38.3, -25.4],
    boulevard: [-2999.96, 30.0, 325.95, -3036.0, 30.8, 360.6],
    ocean: [-3771.17, 31.9, 372.92, -3805.9, 32.7, 336.9],
    pier: [-3928.41, 29.7, 282.66, -3906.9, 30.5, 327.8],
    incline: [-4110.72, 14.7, 111.39, -4151.4, 15.5, 82.3],
  })) {
    await page.evaluate((v) => window.storyDebug.look(...v), at)
    await sleep(5000)
    await shoot('sea-' + name)
  }
  await page.evaluate(() => window.storyDebug.look())
  drives.push('looks along the way to the sea: ' + await frames())
  // N sets one down on the Incline, in the lane and behind the curtain. Then the car drives itself down to the highway.
  await page.keyboard.press('KeyN')
  await page.waitForFunction(() => window.storyState.previewCount === 3 && !window.storyState.changing, null, { timeout: 30000 }).catch(() => {})
  s = await getState()
  assert(s.previewCount === 3 && s.activeScene === 'sm' && Math.hypot(s.x + 3975.1, s.z - 229.9) < 15, `N reaches the California Incline (${s.previewCount}, ${s.x}, ${s.z})`)
  assert(s.stood, 'and all that one sees there stands')
  await shoot('sea-arrive')
  if (!s.seated) {
    await page.keyboard.press('KeyF')
  }
  for (let i = 0; i < 80 && !(await getState()).seated; i++) await sleep(100)
  await sleep(2500)
  await page.keyboard.press('KeyJ')
  await sleep(2700)
  assert((await getState()).hands.window_open, 'Window down on the Incline')
  await page.evaluate(() => { window.__frames = [] })
  await page.keyboard.press('KeyG')
  await sleep(400)
  s = await getState()
  assert(s.seated && s.itself, 'The car knows the way down to the highway')
  const top = s.drivenMetres
  // Five pictures on the way down, and then on until the car is at the highway by itself.
  for (let part = 0; part < 24 && (part < 5 || (await getState()).previewCount === 3); part++) {
    await sleep(7000)
    if (part < 5) await shoot(`sea-drive-${part}`)
    s = await getState()
    drives.push(`Incline ${(s.drivenMetres - top).toFixed(0)} m: ${await frames()}`)
  }
  assert(s.previewCount === 4 && s.activeScene === 'sm', `It drives to the Pacific Coast Highway by itself (${s.previewCount}, ${(s.drivenMetres - top).toFixed(0)} m)`)
  await sleep(1500)
  await shoot('sea-highway')
  await page.keyboard.press('KeyK')
  await sleep(1400)
  assert((await getState()).hands.arm_out, 'Rest an arm above the open window')
  await shoot('sea-sill')
  await page.keyboard.press('KeyK')
  await sleep(1200)
  // It drives on by itself: the wheel back, and stop.
  if ((await getState()).itself) await page.keyboard.press('KeyG')
  await page.keyboard.down('Space')
  for (let i = 0; i < 80 && (await getState()).speed > 0.1; i++) await sleep(100)
  await page.keyboard.up('Space')
  s = await getState()
  assert(!s.itself && s.speed <= 0.1, `The wheel is back, and the car stands (itself=${s.itself}, ${s.speed})`)
  if (!recordOut && await saved()) {
    // Whoever opens the page again here finds the streets standing when the curtain lifts.
    aheadBefore = await page.evaluate(() => { const a = window.atumAhead; return a && { all: a.all, done: a.done, missed: a.missed } })
    const left = await getState()
    const t = Date.now()
    await page.reload({ waitUntil: 'commit' })
    await page.waitForFunction(() => window.curtain === 'open' && window.storyState?.ready === true, null, { timeout: 90000 })
    s = await getState()
    await shoot('sea-again')
    assert(s.stood && s.previewCount === 4 && Math.hypot(s.x - left.x, s.z - left.z) < 5, `The page opened again at the highway, whole (${s.stood}, ${s.previewCount}, ${Math.hypot(s.x - left.x, s.z - left.z).toFixed(1)} m off)`)
    drives.push(`opened again at the highway in ${((Date.now() - t) / 1000).toFixed(1)} s`)
  }
  markMtlPhase('sea_incline_reload')
  // The rest is skipped on foot.
  await page.keyboard.press('KeyF')
  await sleep(2500)
  assert((await getState()).seated === false, 'Out of the car beside the highway')

  // 5. N skips ahead to Fort Point, where the hotel checkpoint is still open.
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
  assert((reached.has('gorda') || reached.has('plaskett') || reached.has('point_sur')) && reached.has('bixby'), `The story entered Highway 1 and reached Bixby (${[...reached]})`)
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
  for (const [id, at] of Object.entries({ wall: [-157.5, 5.3, -139, -279, 60, -500], fort: [-120, 9, -60, -215, 30, -160], under: [-262, 6.5, -190, -280, 90, -480], drive: [180, 6, 60, -260, 70, -480] })) {
    await page.evaluate((v) => window.storyDebug.look(...v), at)
    await sleep(1200)
    await shoot('gate-' + id)
  }
  await page.evaluate(() => window.storyDebug.look())
  drives.push('Fort Point: ' + await frames())
  markMtlPhase('hwy1_fort_point')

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

  // 7. Collect the key before going upstairs to the last view.
  if ((await getState()).seated) {
    await page.keyboard.press('KeyF')
    await page.waitForFunction(() => !window.storyState.seated)
    await sleep(1300)
  }
  await page.evaluate(() => window.storyDebug?.walkToAnchor('sf/golden-gate', 'checkin'))
  await sleep(300)
  await page.keyboard.press('KeyE')
  await sleep(300)
  s = await getState()
  assert(!s.endCardOpen && s.previewCount === 16, 'Collecting the key leaves the view to find')
  for (const target of ['stairs','stairs_top','room','window']) {
    await page.evaluate((name) => window.storyDebug?.walkToAnchor('sf/golden-gate', name), target)
    await sleep(400)
  }
  await page.waitForFunction(() => window.storyState.endCardOpen, null, { timeout: 30000 })
  s = await getState()
  assert(s.previewCount === 17, `The last view at the hotel (${s.previewCount})`)
  assert(s.productionCount >= 1 && s.productionCount < 16, `The last view earns a stamp, skipped stops do not (${s.productionCount})`)
  assert(s.endCardOpen === true, `End card shown (${s.endCardOpen})`)

  await page.keyboard.press('Enter')
  await sleep(300)
  s = await getState()
  assert(s.endCardOpen === false && s.freeRoam === true, `Free roam active after closing end card (endCard=${s.endCardOpen}, freeRoam=${s.freeRoam})`)
  markMtlPhase('bush_hotel')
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
  return {
    all: a.all, done: a.done, taken: a.taken, waited: a.waited, hurried: a.hurried, missed: a.missed,
    pipesAll: a.pipesAll ?? 0, pipesDone: a.pipesDone ?? 0, pipesWarmed: a.pipesWarmed ?? 0, pipesSkipped: a.pipesSkipped ?? 0,
  }
})
if (recordOut) {
  const listJson = await page.evaluate(() => window.atumAhead?.list() ?? '[]')
  assert(JSON.parse(listJson).programs?.length > 0, 'Recorded a nonempty shader list')
  if (!errors.length) writeFileSync(recordOut, listJson)
}
clearInterval(mtlTimer)
const totalMtlCpuSec = mtlCpuSec()
const coldStats = await page.evaluate(() => window.__coldStats ?? null)
const mem = sampleChromeMemoryMb(profileDir)
const scenes = logs.filter((l) => /^(SCENE|PART|STORY BOOT|DASH) /.test(l))

const report = {
  mode,
  url,
  dpr,
  cold: coldSeed ? (coldStats ?? { seed: coldSeed }) : null,
  mtlCompilerCpuSec: totalMtlCpuSec,
  mtlPhases,
  readyMs,
  elapsedSec: Math.round((Date.now() - tStart) / 1000),
  bytesBeforeMove: firstMoveBytes,
  totalTransferBytes: transferBytes,
  ahead: aheadStats,
  aheadBefore,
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
if (host) {
  spawnSync('ssh', ['-o', 'BatchMode=yes', host, `pkill -f user-data-dir=${profileDir}; sleep 1; rm -rf ${profileDir}`])
  there.kill()
} else {
  if (!closed) spawnSync('pkill', ['-9', '-f', profileDir])
  server?.close()
  rmSync(profileDir, { recursive: true, force: true })
}

process.exit(errors.length ? 1 : 0)
