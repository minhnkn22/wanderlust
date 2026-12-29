// Measures WASM heap growth timing (every WebAssembly.Memory.prototype.grow() call's dtMs + frame impact)
// and WASM allocated / committed / Tab / GPU footprint at Room, Bubuey's, Highway 1 (plaskett -> point_sur -> bixby), and End (17/17).
import { createServer } from 'node:http'
import { spawnSync } from 'node:child_process'
import { existsSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { homedir, tmpdir } from 'node:os'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'

const pwEntry = [join(process.cwd(), 'node_modules/playwright/index.js'), join(homedir(), 'wanderlust/node_modules/playwright/index.js')].find((p) => existsSync(p))
const { chromium } = createRequire(import.meta.url)(pwEntry)

const args = process.argv.slice(2)
const arg = (flag, fallback) => { const i = args.indexOf(flag); return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback }
const pageDir = arg('--page', '')
const outJson = arg('--out', '')
const port = Number(arg('--port', '8046'))
const label = arg('--label', 'heap')
const atum = process.env.ATUM ?? join(process.cwd(), 'places/bixby/atum')

const { handler } = await import(pathToFileURL(join(atum, 'tools/play/web/serve.mjs')).href)
const server = createServer(handler(pageDir))
await new Promise((r) => server.listen(port, '127.0.0.1', r))
const url = `http://127.0.0.1:${port}/`

function parseBytes(val, unit) {
  const n = parseFloat(val), u = (unit || 'B').toUpperCase()
  if (u === 'GB' || u === 'G') return n * 1073741824
  if (u === 'MB' || u === 'M') return n * 1048576
  if (u === 'KB' || u === 'K') return n * 1024
  return n
}

function measureFootprint(pid) {
  const r = spawnSync('footprint', ['-p', String(pid)], { encoding: 'utf8', timeout: 15000, maxBuffer: 8 * 1024 * 1024 })
  if (r.status !== 0 || !r.stdout) return null
  const m = r.stdout.match(/(?:phys_footprint|Footprint):\s*([\d.]+)\s*([KMG]?B)/i)
  return m ? +(parseBytes(m[1], m[2]) / 1048576).toFixed(1) : null
}

function sampleOs(profileDir) {
  const r = spawnSync('ps', ['-axo', 'pid,ppid,rss,command'], { encoding: 'utf8', maxBuffer: 8 * 1024 * 1024 })
  const rows = []
  for (const line of (r.stdout || '').split('\n')) {
    const m = line.trim().match(/^(\d+)\s+(\d+)\s+(\d+)\s+(.*)$/)
    if (m) rows.push({ pid: Number(m[1]), ppid: Number(m[2]), rssMB: +(Number(m[3]) / 1024).toFixed(1), cmd: m[4] })
  }
  const main = rows.find((x) => x.cmd.includes(profileDir) && !x.cmd.includes('--type='))
  if (!main) return {}
  const tree = new Set([main.pid])
  let changed = true
  while (changed) {
    changed = false
    for (const x of rows) if (!tree.has(x.pid) && (tree.has(x.ppid) || x.cmd.includes(profileDir))) { tree.add(x.pid); changed = true }
  }
  const kids = rows.filter((x) => tree.has(x.pid) && x.pid !== main.pid)
  const renderer = kids.filter((x) => x.cmd.includes('--type=renderer')).sort((a, b) => b.rssMB - a.rssMB)[0]
  const gpu = kids.find((x) => x.cmd.includes('--type=gpu-process'))
  const tabMB = renderer ? (measureFootprint(renderer.pid) ?? 0) : 0
  const gpuMB = gpu ? (measureFootprint(gpu.pid) ?? 0) : 0
  return { tabMB, gpuMB, totalMB: +(tabMB + gpuMB).toFixed(1) }
}

const INIT = () => {
  const t0 = performance.now()
  const sec = () => +((performance.now() - t0) / 1000).toFixed(2)
  const M = (window.__heapBench = { wasmMems: [], grows: [], frameMaxOnGrow: 0, grewThisFrame: false })
  let prevRaf = 0
  const tick = (t) => {
    if (prevRaf && M.grewThisFrame) {
      const dt = +(t - prevRaf).toFixed(2)
      if (dt > M.frameMaxOnGrow) M.frameMaxOnGrow = dt
      M.grewThisFrame = false
    }
    prevRaf = t
    requestAnimationFrame(tick)
  }
  requestAnimationFrame(tick)

  const seen = new WeakSet()
  const addMem = (m) => { if (m && !seen.has(m)) { seen.add(m); M.wasmMems.push(m) } }
  const OrigMem = WebAssembly.Memory
  WebAssembly.Memory = function (d) { const m = new OrigMem(d); addMem(m); return m }
  WebAssembly.Memory.prototype = OrigMem.prototype
  const origGrow = OrigMem.prototype.grow
  OrigMem.prototype.grow = function (delta) {
    const before = this.buffer.byteLength
    const g0 = performance.now()
    const ret = origGrow.call(this, delta)
    const dtMs = +(performance.now() - g0).toFixed(3)
    const after = this.buffer.byteLength
    M.grewThisFrame = true
    M.grows.push({ t: sec(), beforeMB: +(before / 1048576).toFixed(1), afterMB: +(after / 1048576).toFixed(1), deltaMB: +((after - before) / 1048576).toFixed(1), dtMs })
    return ret
  }
  const scan = (res) => { for (const v of Object.values(res?.instance?.exports ?? {})) if (v instanceof OrigMem) addMem(v); return res }
  const oi = WebAssembly.instantiate
  WebAssembly.instantiate = function (...a) { const p = oi.apply(this, a); return p?.then ? p.then(scan) : scan(p) }
  if (WebAssembly.instantiateStreaming) {
    const ois = WebAssembly.instantiateStreaming
    WebAssembly.instantiateStreaming = function (...a) { return ois.apply(this, a).then(scan) }
  }
  window.__wasmSnap = () => {
    let alloc = 0, comm = 0
    for (const m of M.wasmMems) {
      const buf = m.buffer
      alloc += buf.byteLength
      const u32 = new Uint32Array(buf)
      const pages = buf.byteLength >>> 12
      let nz = 0
      for (let p = 0; p < pages; p++) {
        const base = p << 10
        for (let k = 0; k < 1024; k += 16) {
          if (u32[base + k] | u32[base + k + 1] | u32[base + k + 2] | u32[base + k + 3]) { nz++; break }
        }
      }
      comm += nz * 4096
    }
    return {
      wasmAllocMB: +(alloc / 1048576).toFixed(1),
      wasmCommMB: +(comm / 1048576).toFixed(1),
      growCount: M.grows.length,
      grows: M.grows.slice(),
      frameMaxOnGrow: M.frameMaxOnGrow,
    }
  }
}

const profileDir = mkdtempSync(join(tmpdir(), 'heap-bench-'))
const context = await chromium.launchPersistentContext(profileDir, {
  headless: true,
  channel: 'chrome',
  viewport: { width: 1280, height: 720 },
  deviceScaleFactor: 1,
  args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--enable-precise-memory-info', '--mute-audio'],
})
const page = context.pages()[0] ?? (await context.newPage())
const errors = []
page.on('console', (m) => {
  const t = m.text()
  if (/(?:^|\s)(?:ERROR:|SCRIPT ERROR:|SHADER ERROR:)|shader (?:compilation|linking) failed/i.test(t) || m.type() === 'error') errors.push(t.slice(0, 220))
})
page.on('pageerror', (e) => errors.push('PAGEERROR: ' + String(e).slice(0, 220)))
await page.addInitScript(INIT)

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
const getState = () => page.evaluate(() => window.storyState ?? null)
const waitUntil = async (pred, timeoutMs = 60000) => {
  const end = Date.now() + timeoutMs
  while (Date.now() < end) { const s = await getState(); if (s && pred(s)) return s; await sleep(120) }
  return await getState()
}

try {
  await page.goto(url, { waitUntil: 'commit' })
  await page.waitForFunction(() => window.curtain === 'open' && window.storyState?.ready === true, null, { timeout: 90000 })
  await sleep(1500)
  const roomOs = sampleOs(profileDir)
  const roomWasm = await page.evaluate(() => window.__wasmSnap())
  console.log(`[${label}] ROOM: tab=${roomOs.tabMB} gpu=${roomOs.gpuMB} total=${roomOs.totalMB} | wasm=${roomWasm.wasmAllocMB}(comm ${roomWasm.wasmCommMB}) grows=${roomWasm.growCount}`)

  // Dismiss cards, order at Bubuey's, then advance into Highway 1 (Big Sur).
  await page.focus('#canvas')
  for (let i = 0; i < 4; i++) {
    if ((await getState())?.cardIndex < 0) break
    await page.keyboard.press('Enter'); await sleep(150)
  }
  await page.evaluate(() => window.storyDebug?.walkToAnchor('sm/bubueys', 'bay'))
  await sleep(3000)
  await page.evaluate(() => window.storyDebug?.walkToAnchor('sm/bubueys', 'counter'))
  await sleep(400); await page.keyboard.press('KeyE'); await sleep(600)

  // Press N until activeScene === 'big_sur' (plaskett), then advance to bixby (driving/joining Big Sur stretches).
  let until = Date.now() + 120000
  while (Date.now() < until) {
    const s = await getState()
    if (s && s.activeScene === 'big_sur' && !s.changing) break
    if (s && !s.changing) await page.keyboard.press('KeyN')
    await sleep(250)
  }
  await sleep(1500)
  const hwy1StartOs = sampleOs(profileDir)
  const hwy1StartWasm = await page.evaluate(() => window.__wasmSnap())
  console.log(`[${label}] HWY1(${(await getState())?.stretch}): tab=${hwy1StartOs.tabMB} gpu=${hwy1StartOs.gpuMB} total=${hwy1StartOs.totalMB} | wasm=${hwy1StartWasm.wasmAllocMB}(comm ${hwy1StartWasm.wasmCommMB}) grows=${hwy1StartWasm.growCount}`)

  // Jump through Julia Pfeiffer (mcway) and Bixby (bixby) on Highway 1.
  until = Date.now() + 120000
  while (Date.now() < until) {
    const s = await getState()
    if (s && s.activeScene === 'big_sur' && s.stretch === 'bixby' && !s.changing) break
    if (s && !s.changing) await page.keyboard.press('KeyN')
    await sleep(250)
  }
  await sleep(2000)
  const hwy1BixbyOs = sampleOs(profileDir)
  const hwy1BixbyWasm = await page.evaluate(() => window.__wasmSnap())
  console.log(`[${label}] HWY1(bixby): tab=${hwy1BixbyOs.tabMB} gpu=${hwy1BixbyOs.gpuMB} total=${hwy1BixbyOs.totalMB} | wasm=${hwy1BixbyWasm.wasmAllocMB}(comm ${hwy1BixbyWasm.wasmCommMB}) grows=${hwy1BixbyWasm.growCount}`)

  // Continue to End (sf_bush, 17/17)
  until = Date.now() + 120000
  while (Date.now() < until) {
    const s = await getState()
    if (s && s.activeScene === 'sf_bush' && !s.changing) break
    if (s && !s.changing) await page.keyboard.press('KeyN')
    await sleep(250)
  }
  await sleep(1500)
  await page.evaluate(() => window.storyDebug?.walkToAnchor('sf/golden-gate', 'desk'))
  await sleep(400); await page.keyboard.press('KeyE'); await sleep(1000)
  const endOs = sampleOs(profileDir)
  const endWasm = await page.evaluate(() => window.__wasmSnap())

  const dts = endWasm.grows.map((g) => g.dtMs).sort((a, b) => a - b)
  const growStats = {
    count: dts.length,
    maxDtMs: dts[dts.length - 1] ?? 0,
    p95DtMs: dts[Math.floor(dts.length * 0.95)] ?? 0,
    sumDtMs: +dts.reduce((a, b) => a + b, 0).toFixed(3),
    frameMaxOnGrow: endWasm.frameMaxOnGrow,
  }
  console.log(`[${label}] END: tab=${endOs.tabMB} gpu=${endOs.gpuMB} total=${endOs.totalMB} | wasm=${endWasm.wasmAllocMB}(comm ${endWasm.wasmCommMB}) growStats=${JSON.stringify(growStats)} errors=${errors.length}`)
  if (outJson) {
    writeFileSync(outJson, JSON.stringify({
      label, roomOs, roomWasm: { wasmAllocMB: roomWasm.wasmAllocMB, wasmCommMB: roomWasm.wasmCommMB, growCount: roomWasm.growCount },
      hwy1StartOs, hwy1StartWasm: { wasmAllocMB: hwy1StartWasm.wasmAllocMB, wasmCommMB: hwy1StartWasm.wasmCommMB, growCount: hwy1StartWasm.growCount },
      hwy1BixbyOs, hwy1BixbyWasm: { wasmAllocMB: hwy1BixbyWasm.wasmAllocMB, wasmCommMB: hwy1BixbyWasm.wasmCommMB, growCount: hwy1BixbyWasm.growCount },
      endOs, endWasm: { wasmAllocMB: endWasm.wasmAllocMB, wasmCommMB: endWasm.wasmCommMB, growCount: endWasm.growCount },
      growStats, grows: endWasm.grows, errors,
    }, null, 2))
  }
} finally {
  await context.close()
  server.close()
  rmSync(profileDir, { recursive: true, force: true })
}
