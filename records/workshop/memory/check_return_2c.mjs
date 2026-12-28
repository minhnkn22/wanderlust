// Measure SM -> Highway 1 -> SF (Bush Street) -> return to SM and return to Highway 1
// for Proposal 2c (unclaimed program cleanup + footprint + zero GL errors across return trips).
import { createServer } from 'node:http'
import { execFileSync, spawnSync } from 'node:child_process'
import { existsSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'

const pwEntry = [
  join(process.cwd(), 'node_modules/playwright/index.js'),
  join(process.env.HOME, 'wanderlust/node_modules/playwright/index.js'),
].find((p) => existsSync(p))
const { chromium } = createRequire(import.meta.url)(pwEntry)

const args = process.argv.slice(2)
const arg = (f, d) => { const i = args.indexOf(f); return i >= 0 && i + 1 < args.length ? args[i + 1] : d }
const pageDir = arg('--page', '')
const port = Number(arg('--port', '8079'))
const outFile = arg('--out', '')
const atum = process.env.ATUM ?? join(process.cwd(), 'places/bixby/atum')

function footprintMb(pid) {
  try {
    const out = execFileSync('footprint', ['-p', String(pid)], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] })
    const m = out.match(/phys_footprint:\s+([\d.]+)\s*(KB|MB|GB)/i)
    if (!m) return 0
    const v = Number(m[1]), u = m[2].toUpperCase()
    return Math.round(u === 'GB' ? v * 1024 : u === 'KB' ? v / 1024 : v)
  } catch { return 0 }
}
function sampleFootprint(profileDir) {
  const lines = execFileSync('ps', ['-axo', 'pid=,command='], { encoding: 'utf8' }).split('\n')
  let tab = 0, gpu = 0
  for (const l of lines) {
    if (!l.includes(profileDir)) continue
    const m = l.trim().match(/^(\d+)\s+(.*)$/)
    if (!m) continue
    const pid = Number(m[1]), cmd = m[2]
    if (cmd.includes('--type=gpu-process')) gpu += footprintMb(pid)
    else if (cmd.includes('--type=renderer')) tab += footprintMb(pid)
  }
  return { tabMb: tab, gpuMb: gpu, totalMb: tab + gpu }
}

const { handler } = await import(pathToFileURL(join(atum, 'tools/play/web/serve.mjs')))
const server = createServer(handler(pageDir))
await new Promise((r) => server.listen(port, '127.0.0.1', r))
const profileDir = mkdtempSync(join(tmpdir(), 'ret2c-'))
const context = await chromium.launchPersistentContext(profileDir, {
  viewport: { width: 1280, height: 720 }, deviceScaleFactor: 1, channel: 'chrome', headless: true,
  args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--enable-precise-memory-info', '--mute-audio'],
})
const page = context.pages()[0] ?? (await context.newPage())
const errors = []
page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text().slice(0, 200)) })
page.on('pageerror', (e) => errors.push(String(e).slice(0, 200)))
await page.addInitScript(() => {
  try { localStorage.removeItem('atumAheadPlace') } catch {}
  indexedDB.deleteDatabase('/userfs')
  indexedDB.deleteDatabase('/home/web_user')
  const proto = WebGL2RenderingContext.prototype
  const oCreate = proto.createProgram, oDel = proto.deleteProgram
  window.__progCount = { created: 0, deleted: 0 }
  proto.createProgram = function () { window.__progCount.created++; return oCreate.call(this) }
  proto.deleteProgram = function (p) { if (p) window.__progCount.deleted++; return oDel.call(this, p) }
})

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
await page.goto(`http://127.0.0.1:${port}/`, { waitUntil: 'commit' })
await page.waitForFunction(() => window.curtain === 'open' && window.storyState?.ready === true, null, { timeout: 120000 })
await sleep(3000)

const snap = async (label) => {
  const info = await page.evaluate(() => ({
    scene: window.storyState?.activeScene,
    ahead: window.atumAhead ? { taken: atumAhead.taken, missed: atumAhead.missed, warmed: atumAhead.pipesWarmed, skipped: atumAhead.pipesSkipped } : null,
    progs: window.__progCount,
  }))
  return { label, ...info, mem: sampleFootprint(profileDir) }
}
const jump = async (scene) => {
  const t0 = Date.now()
  await page.evaluate((s) => window.storyDebug?.jumpScene(s), scene)
  await page.waitForFunction((s) => window.storyState?.activeScene === s && !window.storyState?.changing && window.curtain === 'open', scene, { timeout: 120000 })
  await sleep(3000)
  return Date.now() - t0
}

const steps = []
steps.push(await snap('1_sm_start'))
const tHwy = await jump('big_sur'); steps.push({ ...(await snap('2_big_sur')), jumpMs: tHwy })
const tSf = await jump('sf'); steps.push({ ...(await snap('3_sf_fort')), jumpMs: tSf })
const tBush = await jump('sf_bush'); steps.push({ ...(await snap('4_sf_bush')), jumpMs: tBush })
const tRetSm = await jump('sm'); steps.push({ ...(await snap('5_return_sm')), jumpMs: tRetSm })
const tRetHwy = await jump('big_sur'); steps.push({ ...(await snap('6_return_big_sur')), jumpMs: tRetHwy })

const out = { steps, errors }
const text = JSON.stringify(out, null, 2)
if (outFile) writeFileSync(outFile, text)
console.log(text)
const closed = await Promise.race([context.close().then(() => true), sleep(8000).then(() => false)])
if (!closed) spawnSync('pkill', ['-9', '-f', profileDir])
server.close()
rmSync(profileDir, { recursive: true, force: true })
process.exit(errors.length ? 1 : 0)
