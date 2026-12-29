// Repeatable footprint, wire-download, frame-time, and fixed-view benchmark for Wanderlust story page.
// Measures exact macOS `footprint -p` (Tab + GPU + Combined) at three points:
//   1. Room (Dewey room at start, before moving)
//   2. Bubuey's (after Dewey St drive, arriving at Bubuey's and ordering breakfast)
//   3. After the story (17/17 stamps, sf_bush hotel check-in)
// Also reports:
//   - First download wire MB (exact pack.mjs Brotli q=9 lgwin=24 wire bytes of ALL resources fetched before ready, including parts/)
//   - Seconds from opening page to first card
//   - Frames over 50 ms on Dewey Street
//   - Optional fixed-view PNGs (--shots DIR) for pixel-difference verification.

import { createServer } from 'node:http'
import { spawnSync } from 'node:child_process'
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { homedir, tmpdir } from 'node:os'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'
import { brotliCompressSync, constants as z } from 'node:zlib'

const pwPaths = [
  join(process.cwd(), 'node_modules/playwright/index.js'),
  join(homedir(), 'wanderlust/node_modules/playwright/index.js'),
]
const pwEntry = pwPaths.find((p) => existsSync(p))
if (!pwEntry) { console.error('Could not locate playwright'); process.exit(2) }
const { chromium } = createRequire(import.meta.url)(pwEntry)

const args = process.argv.slice(2)
const arg = (flag, fallback) => { const i = args.indexOf(flag); return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback }
const pageDir = arg('--page', '')
const mode = arg('--mode', 'story') // start | story
const progMode = arg('--programs-mode', 'full') // full | half | early | empty
const outJson = arg('--out', '')
const shotDir = arg('--shots', '')
const dpr = Number(arg('--dpr', '1'))
const port = Number(arg('--port', '8045'))
const label = arg('--label', `${mode}:${progMode}`)
const atum = process.env.ATUM ?? join(process.cwd(), 'places/bixby/atum')

if (shotDir) mkdirSync(shotDir, { recursive: true })

function transformPrograms(rawText, mode) {
  if (mode === 'full') return rawText
  const p = JSON.parse(rawText)
  if (mode === 'empty') {
    return JSON.stringify({ version: 2, context: p.context ?? {}, extensions: p.extensions ?? [], first: 0, occasions: ['early', 'drive'], lines: [], shaders: [], programs: [] })
  }
  const bit = dpr > 1 ? 2 : 1
  if (mode === 'half') {
    let keepIdx = 0
    const nextProgs = []
    for (const r of p.programs) {
      if ((r[2] & bit) && (r[3] & 3)) {
        if ((keepIdx++ % 2) === 0) nextProgs.push(r)
      }
    }
    p.programs = nextProgs
    p.first = nextProgs.filter((r) => (r[3] & 1) !== 0).length
    return JSON.stringify(p)
  }
  if (mode === 'early') {
    const nextProgs = p.programs.filter((r) => (r[2] & bit) && (r[3] & 1))
    p.programs = nextProgs
    p.first = nextProgs.length
    return JSON.stringify(p)
  }
  return rawText
}

let customPrograms = null
if (progMode !== 'full') {
  const pPath = join(pageDir, 'programs.json')
  if (existsSync(pPath)) customPrograms = Buffer.from(transformPrograms(readFileSync(pPath, 'utf8'), progMode))
}

const { handler } = await import(pathToFileURL(join(atum, 'tools/play/web/serve.mjs')).href)
const baseHandler = handler(pageDir)
const server = createServer((req, res) => {
  if (customPrograms && (req.url === '/programs.json' || req.url?.startsWith('/programs.json?'))) {
    res.writeHead(200, { 'Content-Type': 'application/json', 'Content-Length': customPrograms.length, 'Cache-Control': 'no-store' })
    res.end(customPrograms)
    return
  }
  baseHandler(req, res)
})
await new Promise((r) => server.listen(port, '127.0.0.1', r))
const url = `http://127.0.0.1:${port}/`

// Compute exact pack.mjs Brotli wire size (quality=9, lgwin=24, 16 MiB chunks for index.pck) for fetched URLs.
const brCache = new Map()
function wireBytesForPath(urlPath) {
  let clean = decodeURIComponent(urlPath.split('?')[0]).replace(/^\/+/, '')
  if (!clean) clean = 'index.html'
  if (brCache.has(clean)) return brCache.get(clean)
  const full = join(pageDir, clean)
  if (!existsSync(full) || !statSync(full).isFile()) return 0
  const brPath = full + '.br'
  if (existsSync(brPath)) {
    const sz = Math.min(statSync(full).size, statSync(brPath).size)
    brCache.set(clean, sz)
    return sz
  }
  const raw = readFileSync(full)
  const LARGE = 16 << 20
  let total = 0
  if (clean === 'index.pck' && raw.length > LARGE) {
    for (let i = 0; i * LARGE < raw.length; i++) {
      const piece = raw.subarray(i * LARGE, (i + 1) * LARGE)
      const comp = brotliCompressSync(piece, { params: { [z.BROTLI_PARAM_QUALITY]: 9, [z.BROTLI_PARAM_LGWIN]: 24, [z.BROTLI_PARAM_SIZE_HINT]: piece.length } })
      total += Math.min(piece.length, comp.length)
    }
  } else {
    const comp = brotliCompressSync(raw, { params: { [z.BROTLI_PARAM_QUALITY]: 9, [z.BROTLI_PARAM_LGWIN]: 24, [z.BROTLI_PARAM_SIZE_HINT]: raw.length } })
    total = Math.min(raw.length, comp.length)
  }
  brCache.set(clean, total)
  return total
}

function parseBytes(val, unit) {
  const n = parseFloat(val), u = (unit || 'B').toUpperCase()
  if (u === 'GB' || u === 'G') return n * 1073741824
  if (u === 'MB' || u === 'M') return n * 1048576
  if (u === 'KB' || u === 'K') return n * 1024
  return n
}

function measureFootprint(pid) {
  const r = spawnSync('footprint', ['-p', String(pid)], { encoding: 'utf8', timeout: 15000, maxBuffer: 8 * 1024 * 1024 })
  if (r.status !== 0 || !r.stdout) return { pid, error: (r.stderr || 'footprint failed').slice(0, 120) }
  const mFoot = r.stdout.match(/(?:phys_footprint|Footprint):\s*([\d.]+)\s*([KMG]?B)/i)
  const fpMB = mFoot ? +(parseBytes(mFoot[1], mFoot[2]) / 1048576).toFixed(1) : null
  const cats = []
  for (const line of r.stdout.split('\n')) {
    const m = line.match(/^\s*([\d.]+)\s+([KMG]?B)\s+([\d.]+)\s+([KMG]?B)\s+([\d.]+)\s+([KMG]?B)\s+(\d+)\s+(.+?)\s*$/)
    if (m && m[8].trim() !== 'TOTAL') {
      cats.push({ cat: m[8].trim(), dirtyMB: +(parseBytes(m[1], m[2]) / 1048576).toFixed(1) })
    }
  }
  cats.sort((a, b) => b.dirtyMB - a.dirtyMB)
  return { pid, footprintMB: fpMB, top: cats.slice(0, 8) }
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
  const rFp = renderer ? measureFootprint(renderer.pid) : null
  const gFp = gpu ? measureFootprint(gpu.pid) : null
  return {
    tabMB: rFp?.footprintMB ?? 0,
    gpuMB: gFp?.footprintMB ?? 0,
    totalMB: +((rFp?.footprintMB ?? 0) + (gFp?.footprintMB ?? 0)).toFixed(1),
    tabTop: rFp?.top ?? [],
    gpuTop: gFp?.top ?? [],
  }
}

const INIT = () => {
  const t0 = performance.now()
  const sec = () => +((performance.now() - t0) / 1000).toFixed(2)
  const M = (window.__bench = {
    wasmMems: [], wasmGrows: [],
    glTex: new Map(), glBuf: new Map(), glRb: new Map(), glProg: 0,
    frames: [], track: false,
  })
  let prev = 0
  const tick = (t) => {
    if (M.track && prev) M.frames.push(+(t - prev).toFixed(1))
    prev = t
    requestAnimationFrame(tick)
  }
  requestAnimationFrame(tick)

  const seen = new WeakSet()
  const addMem = (m, lbl) => { if (m && !seen.has(m)) { seen.add(m); M.wasmMems.push({ m, lbl, initMB: +(m.buffer.byteLength / 1048576).toFixed(1) }) } }
  const OrigMem = WebAssembly.Memory
  WebAssembly.Memory = function (d) { const m = new OrigMem(d); addMem(m, 'new'); return m }
  WebAssembly.Memory.prototype = OrigMem.prototype
  const origGrow = OrigMem.prototype.grow
  OrigMem.prototype.grow = function (delta) {
    const before = this.buffer.byteLength
    const ret = origGrow.call(this, delta)
    const after = this.buffer.byteLength
    M.wasmGrows.push({ t: sec(), beforeMB: +(before / 1048576).toFixed(1), afterMB: +(after / 1048576).toFixed(1) })
    return ret
  }
  const scan = (res, lbl) => {
    for (const [k, v] of Object.entries(res?.instance?.exports ?? {})) if (v instanceof OrigMem) addMem(v, `${lbl}:${k}`)
    return res
  }
  const oi = WebAssembly.instantiate
  WebAssembly.instantiate = function (...a) { const p = oi.apply(this, a); return p?.then ? p.then((r) => scan(r, 'inst')) : scan(p, 'inst') }
  if (WebAssembly.instantiateStreaming) {
    const ois = WebAssembly.instantiateStreaming
    WebAssembly.instantiateStreaming = function (...a) { return ois.apply(this, a).then((r) => scan(r, 'stream')) }
  }

  const bpp = (f) => ({
    0x8058: 4, 0x8C43: 4, 0x8051: 3, 0x8C41: 3, 0x881A: 8, 0x8814: 16, 0x8C3A: 4, 0x8059: 4,
    0x8229: 1, 0x822B: 2, 0x822D: 2, 0x822E: 4, 0x822F: 4, 0x8230: 8, 0x190A: 2,
    0x81A5: 2, 0x81A6: 4, 0x8CAC: 4, 0x88F0: 4, 0x83F0: 0.5, 0x83F1: 0.5, 0x8C4C: 0.5, 0x8C4D: 0.5,
    0x83F2: 1, 0x83F3: 1, 0x8C4E: 1, 0x8C4F: 1, 0x8E8C: 1, 0x8E8D: 1,
  }[f] ?? 4)
  const gl = WebGL2RenderingContext.prototype
  const unit = new WeakMap(), bTex = new WeakMap(), bBuf = new WeakMap()
  const getTex = (c, t) => bTex.get(c)?.get(`${unit.get(c) ?? 0}:${t >= 0x8515 && t <= 0x851A ? 0x8513 : t}`)
  const oAct = gl.activeTexture
  gl.activeTexture = function (u) { unit.set(this, u - 0x84C0); return oAct.call(this, u) }
  const oBT = gl.bindTexture
  gl.bindTexture = function (t, o) { let m = bTex.get(this); if (!m) { m = new Map(); bTex.set(this, m) }; m.set(`${unit.get(this) ?? 0}:${t}`, o); return oBT.call(this, t, o) }
  const oBB = gl.bindBuffer
  gl.bindBuffer = function (t, o) { let m = bBuf.get(this); if (!m) { m = new Map(); bBuf.set(this, m) }; m.set(t, o); return oBB.call(this, t, o) }
  const oDT = gl.deleteTexture; gl.deleteTexture = function (o) { M.glTex.delete(o); return oDT.call(this, o) }
  const oDB = gl.deleteBuffer; gl.deleteBuffer = function (o) { M.glBuf.delete(o); return oDB.call(this, o) }
  const oDR = gl.deleteRenderbuffer; gl.deleteRenderbuffer = function (o) { M.glRb.delete(o); return oDR.call(this, o) }
  const oCP = gl.createProgram; gl.createProgram = function () { M.glProg++; return oCP.call(this) }
  const oDP = gl.deleteProgram; gl.deleteProgram = function (p) { if (p) M.glProg--; return oDP.call(this, p) }

  const recTex = (c, t, lvl, bytes) => {
    const o = getTex(c, t); if (!o) return
    let cur = M.glTex.get(o); if (!cur) { cur = { levels: new Map(), mips: false }; M.glTex.set(o, cur) }
    cur.levels.set(lvl, bytes)
  }
  const oTS2 = gl.texStorage2D
  gl.texStorage2D = function (t, lvls, f, w, h) {
    let sum = 0, cw = w, ch = h
    for (let i = 0; i < lvls; i++) { sum += cw * ch * bpp(f); cw = Math.max(1, cw >> 1); ch = Math.max(1, ch >> 1) }
    recTex(this, t, 0, sum); return oTS2.call(this, t, lvls, f, w, h)
  }
  const oTS3 = gl.texStorage3D
  gl.texStorage3D = function (t, lvls, f, w, h, d) {
    let sum = 0, cw = w, ch = h
    for (let i = 0; i < lvls; i++) { sum += cw * ch * d * bpp(f); cw = Math.max(1, cw >> 1); ch = Math.max(1, ch >> 1) }
    recTex(this, t, 0, sum); return oTS3.call(this, t, lvls, f, w, h, d)
  }
  const oTI2 = gl.texImage2D
  gl.texImage2D = function (...a) {
    if (typeof a[3] === 'number' && typeof a[4] === 'number') recTex(this, a[0], a[1], a[3] * a[4] * bpp(a[2]))
    return oTI2.apply(this, a)
  }
  const oTI3 = gl.texImage3D
  gl.texImage3D = function (...a) {
    if (typeof a[3] === 'number' && typeof a[4] === 'number' && typeof a[5] === 'number') recTex(this, a[0], a[1], a[3] * a[4] * a[5] * bpp(a[2]))
    return oTI3.apply(this, a)
  }
  const oCT2 = gl.compressedTexImage2D
  gl.compressedTexImage2D = function (t, lvl, f, w, h, border, data, ...rest) {
    const bpe = data?.BYTES_PER_ELEMENT ?? 1
    const bytes = (typeof rest[1] === 'number' && rest[1] > 0) ? rest[1] * bpe
      : Math.max(1, Math.ceil(w / 4)) * Math.max(1, Math.ceil(h / 4)) * (bpp(f) < 1 ? 8 : 16)
    recTex(this, t, lvl, bytes)
    return oCT2.call(this, t, lvl, f, w, h, border, data, ...rest)
  }
  const oGM = gl.generateMipmap
  gl.generateMipmap = function (t) { const o = getTex(this, t); if (o && M.glTex.has(o)) M.glTex.get(o).mips = true; return oGM.call(this, t) }
  const oBD = gl.bufferData
  gl.bufferData = function (t, d, u, ...rest) {
    const bpe = d?.BYTES_PER_ELEMENT ?? 1
    const bytes = typeof d === 'number' ? d : ((typeof rest[1] === 'number' && rest[1] > 0) ? rest[1] * bpe : (d?.byteLength ?? 0))
    const o = bBuf.get(this)?.get(t); if (o) M.glBuf.set(o, bytes)
    return oBD.call(this, t, d, u, ...rest)
  }
  const oRBS = gl.renderbufferStorage
  gl.renderbufferStorage = function (t, f, w, h) {
    const r = oRBS.call(this, t, f, w, h)
    const rb = this.getParameter(this.RENDERBUFFER_BINDING); if (rb) M.glRb.set(rb, w * h * bpp(f))
    return r
  }
  const oRBSM = gl.renderbufferStorageMultisample
  gl.renderbufferStorageMultisample = function (t, s, f, w, h) {
    const r = oRBSM.call(this, t, s, f, w, h)
    const rb = this.getParameter(this.RENDERBUFFER_BINDING); if (rb) M.glRb.set(rb, w * h * Math.max(1, s) * bpp(f))
    return r
  }

  window.__snap = () => {
    let wasmAlloc = 0, wasmCommitted = 0
    for (const { m } of M.wasmMems) {
      const buf = m.buffer
      wasmAlloc += buf.byteLength
      const u32 = new Uint32Array(buf)
      const pages = buf.byteLength >>> 12
      let nz = 0
      for (let p = 0; p < pages; p++) {
        const base = p << 10
        for (let k = 0; k < 1024; k += 16) {
          if (u32[base + k] | u32[base + k + 1] | u32[base + k + 2] | u32[base + k + 3]) { nz++; break }
        }
      }
      wasmCommitted += nz * 4096
    }
    let texB = 0
    for (const cur of M.glTex.values()) {
      let sum = 0
      for (const b of cur.levels.values()) sum += b
      if (cur.mips && cur.levels.size === 1) sum *= 4 / 3
      texB += sum
    }
    let bufB = 0; for (const b of M.glBuf.values()) bufB += b
    let rbB = 0; for (const b of M.glRb.values()) rbB += b
    const js = performance.memory ? +(performance.memory.usedJSHeapSize / 1048576).toFixed(1) : 0
    return {
      wasmAllocMB: +(wasmAlloc / 1048576).toFixed(1),
      wasmCommittedMB: +(wasmCommitted / 1048576).toFixed(1),
      wasmGrows: M.wasmGrows.slice(),
      jsHeapMB: js,
      glTexMB: +(texB / 1048576).toFixed(1), glTexCount: M.glTex.size,
      glBufMB: +(bufB / 1048576).toFixed(1), glBufCount: M.glBuf.size,
      glRbMB: +(rbB / 1048576).toFixed(1),
      glProgs: M.glProg,
      ahead: window.atumAhead ? { all: window.atumAhead.all, done: window.atumAhead.done, taken: window.atumAhead.taken, missed: window.atumAhead.missed } : null,
    }
  }
}

const profileDir = mkdtempSync(join(tmpdir(), 'fp-bench-'))
const context = await chromium.launchPersistentContext(profileDir, {
  headless: true,
  channel: 'chrome',
  viewport: { width: 1280, height: 720 },
  deviceScaleFactor: dpr,
  args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--enable-precise-memory-info', '--mute-audio'],
})
const page = context.pages()[0] ?? (await context.newPage())
const errors = []
let transferBytes = 0
const fetchedBeforeReady = []
let readyCaptured = false
page.on('console', (m) => {
  const t = m.text()
  if (/(?:^|\s)(?:ERROR:|SCRIPT ERROR:|SHADER ERROR:)|shader (?:compilation|linking) failed/i.test(t) || m.type() === 'error') errors.push(t.slice(0, 220))
})
page.on('pageerror', (e) => errors.push('PAGEERROR: ' + String(e).slice(0, 220)))
page.on('response', (r) => {
  if (r.status() === 200) {
    const cl = Number(r.headers()['content-length'] ?? 0)
    if (cl > 0) transferBytes += cl
    if (!readyCaptured) {
      try {
        const u = new URL(r.url())
        fetchedBeforeReady.push({ path: u.pathname, raw: cl })
      } catch {}
    }
  }
})
await page.addInitScript(INIT)

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
const getState = () => page.evaluate(() => window.storyState ?? null)
const waitUntil = async (pred, timeoutMs = 60000) => {
  const end = Date.now() + timeoutMs
  while (Date.now() < end) { const st = await getState(); if (st && pred(st)) return st; await sleep(100) }
  return await getState()
}
const shoot = async (name) => {
  if (!shotDir) return
  await page.screenshot({ path: join(shotDir, `${name}.png`) })
}

try {
  const t0 = Date.now()
  await page.goto(url, { waitUntil: 'commit' })
  await page.waitForFunction(() => window.curtain === 'open' && window.storyState?.ready === true, null, { timeout: 90000 })
  const readyMs = Date.now() - t0
  readyCaptured = true
  const bytesBeforeMove = transferBytes
  // Wait briefly for initial frame settle before taking Room footprint.
  await sleep(1500)
  const startOs = sampleOs(profileDir)
  const startInv = await page.evaluate(() => window.__snap())

  // Compute exact Brotli wire bytes (matching pack.mjs q=9 lgwin=24) of EVERY resource fetched before ready (base + parts/).
  let wireBase = 0, wireParts = 0, rawBase = 0, rawParts = 0
  const seenPaths = new Set()
  for (const item of fetchedBeforeReady) {
    if (seenPaths.has(item.path)) continue
    seenPaths.add(item.path)
    const wb = wireBytesForPath(item.path)
    if (item.path.startsWith('/parts/')) { wireParts += wb; rawParts += item.raw }
    else { wireBase += wb; rawBase += item.raw }
  }
  const wireBeforePlayMB = +((wireBase + wireParts) / 1e6).toFixed(2)
  const wireBeforePlayMiB = +((wireBase + wireParts) / 1048576).toFixed(2)
  const wireBreakdown = {
    totalDecimalMB: wireBeforePlayMB,
    totalMiB: wireBeforePlayMiB,
    baseDecimalMB: +(wireBase / 1e6).toFixed(2),
    partsDecimalMB: +(wireParts / 1e6).toFixed(2),
    rawTotalMiB: +((rawBase + rawParts) / 1048576).toFixed(2),
    partsCount: [...seenPaths].filter((p) => p.startsWith('/parts/')).length,
  }

  console.log(`[${label}] ROOM (ready=${(readyMs / 1000).toFixed(2)}s, firstWire=${wireBeforePlayMB}MB [base ${wireBreakdown.baseDecimalMB} + parts ${wireBreakdown.partsDecimalMB}]): tab=${startOs.tabMB} + gpu=${startOs.gpuMB} = ${startOs.totalMB} MB | wasm=${startInv.wasmAllocMB}MB(comm ${startInv.wasmCommittedMB}MB) js=${startInv.jsHeapMB}MB glTex=${startInv.glTexMB}MB(${startInv.glTexCount}) glBuf=${startInv.glBufMB}MB(${startInv.glBufCount}) glRb=${startInv.glRbMB}MB progs=${startInv.glProgs} ahead=${JSON.stringify(startInv.ahead)}`)

  let bubueysOs = null, bubueysInv = null, endOs = null, endInv = null, deweyFrames = null, endState = null
  if (mode === 'story') {
    await page.focus('#canvas')
    for (let i = 0; i < 4; i++) {
      const st = await getState()
      if (st.cardIndex < 0) break
      await page.keyboard.press('Enter')
      await sleep(200)
    }
    if (shotDir) {
      await page.evaluate(() => window.storyDebug?.setHour(9.0))
      await sleep(400)
      await shoot('01_room')
    }
    await page.keyboard.down('KeyW'); await sleep(1300); await page.keyboard.up('KeyW')
    await sleep(150); await page.keyboard.press('KeyE'); await sleep(900)
    await page.keyboard.down('KeyW'); await sleep(3800); await page.keyboard.up('KeyW')
    await sleep(200); await page.keyboard.press('KeyF'); await sleep(2200)

    // Measure Dewey Street drive frames specifically (frames > 50 ms on Dewey Street).
    await page.evaluate(() => { window.__bench.frames = []; window.__bench.track = true })
    await page.keyboard.down('KeyW'); await sleep(1500); await page.keyboard.up('KeyW')
    await sleep(200); await page.keyboard.press('KeyG')
    await sleep(14000)
    deweyFrames = await page.evaluate(() => {
      window.__bench.track = false
      const f = window.__bench.frames.slice().sort((a, b) => a - b)
      return { n: f.length, med: f[f.length >> 1] ?? 0, p95: f[Math.floor(f.length * 0.95)] ?? 0, max: f[f.length - 1] ?? 0, top5: f.slice(-5).reverse(), over50: f.filter((v) => v > 50).length }
    })

    if (shotDir) {
      await page.evaluate(() => { window.storyDebug?.setHour(9.0); window.storyDebug?.look(316.74, 18.48, 1175.06, 288.01, 18.98, 1134.13) })
      await sleep(1500)
      await shoot('02_town_0250_on')
      await page.evaluate(() => window.storyDebug?.look())
      await sleep(300)
    }

    // Jump to Bubuey's, order breakfast, measure Bubuey's footprint + fixed view.
    await page.evaluate(() => window.storyDebug?.walkToAnchor('sm/bubueys', 'bay'))
    await sleep(4500)
    await page.keyboard.press('KeyF'); await sleep(400)
    await page.evaluate(() => window.storyDebug?.walkToAnchor('sm/bubueys', 'counter'))
    await sleep(500); await page.keyboard.press('KeyE'); await sleep(1000)
    if (shotDir) {
      await page.evaluate(() => { window.storyDebug?.setHour(9.0); window.storyDebug?.view('sm/bubueys', 'counter') })
      await sleep(1000)
      await shoot('03_bubueys_counter')
      await page.evaluate(() => window.storyDebug?.view())
      await sleep(300)
    }
    bubueysOs = sampleOs(profileDir)
    bubueysInv = await page.evaluate(() => window.__snap())
    console.log(`[${label}] BUBUEYS: tab=${bubueysOs.tabMB} + gpu=${bubueysOs.gpuMB} = ${bubueysOs.totalMB} MB | wasm=${bubueysInv.wasmAllocMB}MB(comm ${bubueysInv.wasmCommittedMB}MB) js=${bubueysInv.jsHeapMB}MB glTex=${bubueysInv.glTexMB}MB(${bubueysInv.glTexCount}) glBuf=${bubueysInv.glBufMB}MB(${bubueysInv.glBufCount}) progs=${bubueysInv.glProgs} deweyFrames=${JSON.stringify(deweyFrames)}`)

    // Advance through all legs to Fort Point, then Bush Street, then hotel check-in.
    const until = Date.now() + 180000
    while (Date.now() < until) {
      const s = await getState()
      if (s && s.previewCount >= 16 && !s.changing) break
      if (s && !s.changing) await page.keyboard.press('KeyN')
      await sleep(250)
    }
    await sleep(1000)
    await page.keyboard.press('KeyN')
    await waitUntil((s) => s.activeScene === 'sf_bush' && !s.changing, 60000)
    await sleep(2000)
    await page.evaluate(() => window.storyDebug?.walkToAnchor('sf/golden-gate', 'desk'))
    await sleep(400); await page.keyboard.press('KeyE'); await sleep(1200)
    if (shotDir) {
      await page.evaluate(() => window.storyDebug?.setHour(9.0))
      await sleep(400)
      await shoot('04_bush_end')
    }

    endOs = sampleOs(profileDir)
    endInv = await page.evaluate(() => window.__snap())
    endState = await getState()
    console.log(`[${label}] END (scene=${endState?.activeScene}, stamps=${endState?.previewCount}, dl=${(transferBytes / 1048576).toFixed(1)}MB): tab=${endOs.tabMB} + gpu=${endOs.gpuMB} = ${endOs.totalMB} MB | wasm=${endInv.wasmAllocMB}MB(comm ${endInv.wasmCommittedMB}MB) js=${endInv.jsHeapMB}MB glTex=${endInv.glTexMB}MB(${endInv.glTexCount}) glBuf=${endInv.glBufMB}MB(${endInv.glBufCount}) progs=${endInv.glProgs} ahead=${JSON.stringify(endInv.ahead)}`)
  }

  console.log(`[${label}] ERRORS: ${errors.length}`, errors.slice(0, 5))
  if (outJson) {
    writeFileSync(outJson, JSON.stringify({
      label, dpr, mode, progMode, readyMs, bytesBeforeMove, wireBreakdown,
      totalTransferBytes: transferBytes,
      startOs, startInv, bubueysOs, bubueysInv, endOs, endInv,
      deweyFrames, endState, errors,
    }, null, 2))
  }
} finally {
  await context.close()
  server.close()
  rmSync(profileDir, { recursive: true, force: true })
}
