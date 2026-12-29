// Measures travel-overlap WASM heap & macOS footprint peaks for:
//   (1) Highway 1 (big_sur / bixby) -> Fort Point (sf)
//   (2) Santa Monica (sm) -> Bush Street (sf_bush)
//   (3) Distant Highway 1 stretches (point_sur -> bixby)
// Each jump runs in a fresh Chrome tab/profile so WASM linear memory peak is isolated.
// Also optionally captures 3 Highway 1 fixed views (bixby, little_sur, point_sur) at hour 10.0
// and 8 canonical venue views (for Part A raw vs BC7 visual comparison).

import { createServer } from 'node:http'
import { spawnSync } from 'node:child_process'
import { existsSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { homedir, tmpdir } from 'node:os'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'

const pwPaths = [
  join(process.cwd(), 'node_modules/playwright/index.js'),
  join(homedir(), 'wanderlust/node_modules/playwright/index.js'),
]
const pwEntry = pwPaths.find((p) => existsSync(p))
if (!pwEntry) { console.error('Could not locate playwright'); process.exit(2) }
const { chromium } = createRequire(import.meta.url)(pwEntry)

const args = process.argv.slice(2)
const arg = (flag, fallback) => { const i = args.indexOf(flag); return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback }
const hasFlag = (flag) => args.includes(flag)

const pageDir = arg('--page', '')
const outJson = arg('--out', '')
const shotDir = arg('--shots', '')
const doJumps = !hasFlag('--shots-only')
const doVenueShots = hasFlag('--venue-shots')
const doRoadShots = hasFlag('--road-shots') || !!shotDir
const dpr = Number(arg('--dpr', '1'))
const port = Number(arg('--port', '8048'))
const label = arg('--label', 'run')
const atum = process.env.ATUM ?? join(process.cwd(), 'places/bixby/atum')

if (!pageDir || !existsSync(pageDir)) { console.error('Missing --page'); process.exit(2) }
if (shotDir) mkdirSync(shotDir, { recursive: true })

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
  if (r.status !== 0 || !r.stdout) return { pid, footprintMB: 0, top: [] }
  const mFoot = r.stdout.match(/(?:phys_footprint|Footprint):\s*([\d.]+)\s*([KMG]?B)/i)
  const fpMB = mFoot ? +(parseBytes(mFoot[1], mFoot[2]) / 1048576).toFixed(1) : 0
  const cats = []
  for (const line of r.stdout.split('\n')) {
    const m = line.match(/^\s*([\d.]+)\s+([KMG]?B)\s+([\d.]+)\s+([KMG]?B)\s+([\d.]+)\s+([KMG]?B)\s+(\d+)\s+(.+?)\s*$/)
    if (m && m[8].trim() !== 'TOTAL') {
      cats.push({ cat: m[8].trim(), dirtyMB: +(parseBytes(m[1], m[2]) / 1048576).toFixed(1) })
    }
  }
  cats.sort((a, b) => b.dirtyMB - a.dirtyMB)
  return { pid, footprintMB: fpMB, top: cats.slice(0, 6) }
}

function findPids(profileDir) {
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
  return { rendererPid: renderer?.pid, gpuPid: gpu?.pid }
}

function sampleOs(profileDir, cachedPids = null) {
  const pids = (cachedPids?.rendererPid && cachedPids?.gpuPid) ? cachedPids : findPids(profileDir)
  const rFp = pids.rendererPid ? measureFootprint(pids.rendererPid) : null
  const gFp = pids.gpuPid ? measureFootprint(pids.gpuPid) : null
  return {
    tabMB: rFp?.footprintMB ?? 0,
    gpuMB: gFp?.footprintMB ?? 0,
    totalMB: +((rFp?.footprintMB ?? 0) + (gFp?.footprintMB ?? 0)).toFixed(1),
    tabTop: rFp?.top ?? [],
    gpuTop: gFp?.top ?? [],
    pids,
  }
}

const INIT = () => {
  const t0 = performance.now()
  const sec = () => +((performance.now() - t0) / 1000).toFixed(2)
  const M = (window.__bench = {
    wasmMems: [], wasmGrows: [],
    glTex: new Map(), glBuf: new Map(), glRb: new Map(), glProg: 0,
  })
  const seen = new WeakSet()
  const addMem = (m, lbl) => { if (m && !seen.has(m)) { seen.add(m); M.wasmMems.push({ m, lbl }) } }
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
  const oAct = gl.activeTexture; gl.activeTexture = function (u) { unit.set(this, u - 0x84C0); return oAct.call(this, u) }
  const oBT = gl.bindTexture; gl.bindTexture = function (t, o) { let m = bTex.get(this); if (!m) { m = new Map(); bTex.set(this, m) }; m.set(`${unit.get(this) ?? 0}:${t}`, o); return oBT.call(this, t, o) }
  const oBB = gl.bindBuffer; gl.bindBuffer = function (t, o) { let m = bBuf.get(this); if (!m) { m = new Map(); bBuf.set(this, m) }; m.set(t, o); return oBB.call(this, t, o) }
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
  const oTS2 = gl.texStorage2D; gl.texStorage2D = function (t, lvls, f, w, h) { let sum = 0, cw = w, ch = h; for (let i = 0; i < lvls; i++) { sum += cw * ch * bpp(f); cw = Math.max(1, cw >> 1); ch = Math.max(1, ch >> 1) }; recTex(this, t, 0, sum); return oTS2.call(this, t, lvls, f, w, h) }
  const oTS3 = gl.texStorage3D; gl.texStorage3D = function (t, lvls, f, w, h, d) { let sum = 0, cw = w, ch = h; for (let i = 0; i < lvls; i++) { sum += cw * ch * d * bpp(f); cw = Math.max(1, cw >> 1); ch = Math.max(1, ch >> 1) }; recTex(this, t, 0, sum); return oTS3.call(this, t, lvls, f, w, h, d) }
  const oTI2 = gl.texImage2D; gl.texImage2D = function (...a) { if (typeof a[3] === 'number' && typeof a[4] === 'number') recTex(this, a[0], a[1], a[3] * a[4] * bpp(a[2])); return oTI2.apply(this, a) }
  const oCTI2 = gl.compressedTexImage2D; gl.compressedTexImage2D = function (t, lvl, inf, w, h, b, data, ...rest) { const bpe = data?.BYTES_PER_ELEMENT ?? 1; const bytes = (typeof rest[1] === 'number' && rest[1] > 0) ? rest[1] * bpe : Math.max(1, Math.ceil(w / 4)) * Math.max(1, Math.ceil(h / 4)) * (bpp(inf) < 1 ? 8 : 16); recTex(this, t, lvl, bytes); return oCTI2.call(this, t, lvl, inf, w, h, b, data, ...rest) }
  const oGM = gl.generateMipmap; gl.generateMipmap = function (t) { const o = getTex(this, t); if (o && M.glTex.has(o)) M.glTex.get(o).mips = true; return oGM.call(this, t) }
  const oBD = gl.bufferData; gl.bufferData = function (t, src, u, ...rest) { const bpe = src?.BYTES_PER_ELEMENT ?? 1; const bytes = typeof src === 'number' ? src : ((typeof rest[1] === 'number' && rest[1] > 0) ? rest[1] * bpe : (src?.byteLength ?? 0)); const o = bBuf.get(this)?.get(t); if (o) M.glBuf.set(o, bytes); return oBD.call(this, t, src, u, ...rest) }
  const oRBS = gl.renderbufferStorage; gl.renderbufferStorage = function (t, f, w, h) { const r = oRBS.call(this, t, f, w, h); const o = this.getParameter(0x8CA7); if (o) M.glRb.set(o, w * h * bpp(f)); return r }
  const oRBSM = gl.renderbufferStorageMultisample; gl.renderbufferStorageMultisample = function (t, s, f, w, h) { const r = oRBSM.call(this, t, s, f, w, h); const o = this.getParameter(0x8CA7); if (o) M.glRb.set(o, w * h * Math.max(1, s) * bpp(f)); return r }

  window.__snapMem = () => {
    let wasmAlloc = 0, wasmCommit = 0
    for (const w of M.wasmMems) {
      const buf = w.m.buffer
      wasmAlloc += buf.byteLength
      const u32 = new Uint32Array(buf)
      let nz = 0
      for (let i = 0; i < u32.length; i += 1024) {
        const end = Math.min(i + 1024, u32.length)
        for (let j = i; j < end; j += 16) if (u32[j] !== 0) { nz++; break }
      }
      wasmCommit += nz * 4096
    }
    let texB = 0, bufB = 0, rbB = 0
    for (const t of M.glTex.values()) {
      let s = 0; for (const v of t.levels.values()) s += v
      if (t.mips && t.levels.size === 1) s *= 4 / 3
      texB += s
    }
    for (const v of M.glBuf.values()) bufB += v
    for (const v of M.glRb.values()) rbB += v
    const js = performance.memory ? +(performance.memory.usedJSHeapSize / 1048576).toFixed(1) : 0
    return {
      wasmAllocMB: +(wasmAlloc / 1048576).toFixed(1),
      wasmCommitMB: +(wasmCommit / 1048576).toFixed(1),
      jsMB: js,
      glTexMB: +(texB / 1048576).toFixed(1),
      glBufMB: +(bufB / 1048576).toFixed(1),
      glRbMB: +(rbB / 1048576).toFixed(1),
      glTexCount: M.glTex.size,
      grows: M.wasmGrows.slice(-4),
    }
  }
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))

async function launchSession() {
  const profileDir = mkdtempSync(join(tmpdir(), 'travel-bench-'))
  const ctx = await chromium.launchPersistentContext(profileDir, {
    channel: 'chrome',
    headless: true,
    viewport: { width: 1280, height: 720 },
    deviceScaleFactor: dpr,
    args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--enable-precise-memory-info', '--mute-audio'],
  })
  const page = ctx.pages()[0] || await ctx.newPage()
  const errors = []
  page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`))
  page.on('console', (m) => { if (m.type() === 'error') errors.push(`console: ${m.text()}`) })
  await page.addInitScript(INIT)
  await page.goto(url, { waitUntil: 'domcontentloaded' })
  await page.waitForFunction(() => window.curtain === 'open' && window.storyState && window.storyState.ready && !window.storyState.changing, null, { timeout: 90000 })
  await page.keyboard.press('Space') // skip intro cards
  await sleep(1000)
  return {
    profileDir, ctx, page, errors,
    close: async () => { await ctx.close().catch(() => {}); rmSync(profileDir, { recursive: true, force: true }) },
  }
}

async function waitSettled(page, pred, timeoutMs = 90000) {
  const end = Date.now() + timeoutMs
  while (Date.now() < end) {
    const st = await page.evaluate(() => window.storyState).catch(() => null)
    if (st && pred(st)) return st
    await sleep(200)
  }
  return await page.evaluate(() => window.storyState).catch(() => null)
}

async function measureJump(name, setupFn, jumpFn, donePred) {
  const sess = await launchSession()
  const { page, profileDir, errors } = sess
  try {
    await setupFn(page)
    await sleep(1500)
    const beforeMem = await page.evaluate(() => window.__snapMem())
    const beforeOs = sampleOs(profileDir)
    const pids = beforeOs.pids

    // Kick off jump and poll OS footprint + WASM heap aggressively until donePred holds.
    let peak = {
      tabMB: beforeOs.tabMB, gpuMB: beforeOs.gpuMB, totalMB: beforeOs.totalMB,
      wasmAllocMB: beforeMem.wasmAllocMB, wasmCommitMB: beforeMem.wasmCommitMB,
      glTexMB: beforeMem.glTexMB, glBufMB: beforeMem.glBufMB,
    }
    const samples = []
    await jumpFn(page)
    const t0 = Date.now()
    const end = t0 + 90000
    let settledAt = null
    let lastFpAt = 0
    while (Date.now() < end) {
      const mem = await page.evaluate(() => window.__snapMem()).catch(() => null)
      const st = await page.evaluate(() => window.storyState).catch(() => null)
      if (mem) {
        if (mem.wasmAllocMB > peak.wasmAllocMB) peak.wasmAllocMB = mem.wasmAllocMB
        if (mem.wasmCommitMB > peak.wasmCommitMB) peak.wasmCommitMB = mem.wasmCommitMB
        if (mem.glTexMB > peak.glTexMB) peak.glTexMB = mem.glTexMB
        if (mem.glBufMB > peak.glBufMB) peak.glBufMB = mem.glBufMB
      }
      // Sample OS footprint at ~1.2 s intervals (avoid suspending Chrome's GPU watchdog with back-to-back footprint calls).
      const nowMs = Date.now()
      if (nowMs - lastFpAt >= 1200) {
        lastFpAt = nowMs
        const os = sampleOs(profileDir, pids)
        if (os.tabMB > peak.tabMB) peak.tabMB = os.tabMB
        if (os.gpuMB > peak.gpuMB) peak.gpuMB = os.gpuMB
        if (os.totalMB > peak.totalMB) peak.totalMB = os.totalMB
        samples.push({ tMs: nowMs - t0, tabMB: os.tabMB, gpuMB: os.gpuMB, totalMB: os.totalMB, wasmAllocMB: mem?.wasmAllocMB, wasmCommitMB: mem?.wasmCommitMB, glTexMB: mem?.glTexMB, glBufMB: mem?.glBufMB, changing: st?.changing, scene: st?.activeScene, stretch: st?.stretch, stretches: st?.stretches })
      }
      if (st && donePred(st)) {
        if (!settledAt) settledAt = Date.now()
        if (Date.now() - settledAt >= 1500) break
      }
      await sleep(250)
    }
    const afterMem = await page.evaluate(() => window.__snapMem())
    const afterOs = sampleOs(profileDir, pids)
    const stEnd = await page.evaluate(() => window.storyState)
    if (!stEnd || !donePred(stEnd)) {
      throw new Error(`Jump ${name} did not reach target state! endState=${JSON.stringify({ scene: stEnd?.activeScene, stretch: stEnd?.stretch, stretches: stEnd?.stretches, changing: stEnd?.changing, notice: stEnd?.notice })}`)
    }
    const out = {
      name,
      durationMs: settledAt ? settledAt - t0 : -1,
      endState: { scene: stEnd?.activeScene, stretch: stEnd?.stretch, stretches: stEnd?.stretches, changing: stEnd?.changing },
      before: { tabMB: beforeOs.tabMB, gpuMB: beforeOs.gpuMB, totalMB: beforeOs.totalMB, ...beforeMem },
      peak,
      after: { tabMB: afterOs.tabMB, gpuMB: afterOs.gpuMB, totalMB: afterOs.totalMB, ...afterMem },
      deltaPeakVsBefore: {
        wasmAllocMB: +(peak.wasmAllocMB - beforeMem.wasmAllocMB).toFixed(1),
        wasmCommitMB: +(peak.wasmCommitMB - beforeMem.wasmCommitMB).toFixed(1),
        tabMB: +(peak.tabMB - beforeOs.tabMB).toFixed(1),
        gpuMB: +(peak.gpuMB - beforeOs.gpuMB).toFixed(1),
        totalMB: +(peak.totalMB - beforeOs.totalMB).toFixed(1),
      },
      errors,
      sampleCount: samples.length,
    }
    console.log(`JUMP ${name}: before=${beforeOs.tabMB}+${beforeOs.gpuMB}=${beforeOs.totalMB}MB (WASM ${beforeMem.wasmAllocMB}/${beforeMem.wasmCommitMB}) -> peak=${peak.tabMB}+${peak.gpuMB}=${peak.totalMB}MB (WASM ${peak.wasmAllocMB}/${peak.wasmCommitMB}) -> after=${afterOs.tabMB}+${afterOs.gpuMB}=${afterOs.totalMB}MB (err=${errors.length})`)
    return out
  } finally {
    await sess.close()
  }
}

const report = { label, dpr, jumps: {}, shots: [] }

if (doJumps) {
  // Jump 1: Highway 1 (bixby) -> Fort Point (sf)
  report.jumps.hwy1_to_fort_point = await measureJump(
    'hwy1_to_fort_point',
    async (page) => {
      await page.evaluate(() => window.storyDebug.jumpScene('big_sur'))
      const s1 = await waitSettled(page, (s) => s.activeScene === 'big_sur' && !s.changing)
      if (s1?.activeScene !== 'big_sur') throw new Error(`Jump 1 setup failed to enter big_sur: ${JSON.stringify(s1)}`)
      await page.evaluate(() => window.storyDebug.goStretch('bixby', -66.0, -166.0))
      const s2 = await waitSettled(page, (s) => s.activeScene === 'big_sur' && s.stretch === 'bixby' && !s.changing)
      if (s2?.stretch !== 'bixby') throw new Error(`Jump 1 setup failed to enter bixby: ${JSON.stringify(s2)}`)
    },
    async (page) => { await page.evaluate(() => window.storyDebug.jumpScene('sf')) },
    (s) => s.activeScene === 'sf' && !s.changing,
  )

  // Jump 2: Santa Monica (sm) -> Bush Street (sf_bush)
  report.jumps.sm_to_bush = await measureJump(
    'sm_to_bush',
    async (page) => {
      await waitSettled(page, (s) => s.activeScene === 'sm' && !s.changing)
    },
    async (page) => { await page.evaluate(() => window.storyDebug.jumpScene('sf_bush')) },
    (s) => s.activeScene === 'sf_bush' && !s.changing,
  )

  // Jump 3: Distant stretches on Highway 1 (plaskett -> bixby, ~75 km apart)
  report.jumps.distant_stretches = await measureJump(
    'distant_stretches',
    async (page) => {
      await page.evaluate(() => window.storyDebug.jumpScene('big_sur'))
      const s1 = await waitSettled(page, (s) => s.activeScene === 'big_sur' && s.stretch === 'plaskett' && !s.changing)
      if (s1?.stretch !== 'plaskett') throw new Error(`Jump 3 setup failed to enter plaskett: ${JSON.stringify(s1)}`)
    },
    async (page) => { await page.evaluate(() => window.storyDebug.goStretch('bixby', -66.0, -166.0)) },
    (s) => s.activeScene === 'big_sur' && s.stretch === 'bixby' && !s.changing,
  )
}

if (shotDir && (doRoadShots || doVenueShots)) {
  const sess = await launchSession()
  const { page } = sess
  try {
    const shoot = async (name) => {
      await sleep(700)
      const p = join(shotDir, `${name}.png`)
      await page.screenshot({ path: p })
      report.shots.push(name)
      console.log(`SHOT ${name}`)
    }
    await page.evaluate(() => window.storyDebug.setHour(10.0))
    await sleep(400)

    if (doVenueShots) {
      // 1. Dewey room
      await shoot('01_dewey_room')
      // 2. Dewey forecourt (open door, stand at bay looking toward house & car)
      await page.evaluate(() => window.storyDebug.walkToAnchor('sm/dewey', 'bay'))
      await sleep(800)
      await page.evaluate(() => window.storyDebug.look(431.0, 15.2, 1230.0, 444.0, 15.0, 1223.0))
      await shoot('02_dewey_forecourt')
      await page.evaluate(() => window.storyDebug.look())
      // 3 & 4. Bubuey's counter & court
      await page.evaluate(() => window.storyDebug.walkToAnchor('sm/bubueys', 'bay'))
      await sleep(5000)
      await page.evaluate(() => window.storyDebug.walkToAnchor('sm/bubueys', 'counter'))
      await sleep(1500)
      await page.evaluate(() => window.storyDebug.view('sm/bubueys', 'counter'))
      await shoot('03_bubueys_counter')
      await page.evaluate(() => window.storyDebug.view('sm/bubueys', 'seat'))
      await shoot('04_bubueys_court')
      await page.evaluate(() => window.storyDebug.view())
      // 5, 6, 7, 8. Golden Gate Hotel lobby, stairs, room, Bush Street
      await page.evaluate(() => window.storyDebug.jumpScene('sf_bush'))
      await waitSettled(page, (s) => s.activeScene === 'sf_bush' && !s.changing)
      await sleep(2500)
      await page.evaluate(() => window.storyDebug.setHour(10.0))
      for (const [id, fname] of [['lobby', '05_hotel_lobby'], ['stairs', '06_hotel_stairs'], ['room', '07_hotel_room'], ['street', '08_bush_street']]) {
        await page.evaluate((v) => window.storyDebug.view('sf/golden-gate', v), id)
        await shoot(fname)
      }
      await page.evaluate(() => window.storyDebug.view())
    }

    if (doRoadShots) {
      await page.evaluate(() => window.storyDebug.jumpScene('big_sur'))
      await waitSettled(page, (s) => s.activeScene === 'big_sur' && !s.changing)
      await page.evaluate(() => window.storyDebug.setHour(10.0))
      // 3 Highway 1 views overlooking forest floor in bixby, little_sur, point_sur
      const hwyViews = [
        ['09_bixby_forest', 'bixby', 190.3, -1644.3],
        ['10_little_sur_forest', 'little_sur', -98.7, 1776.7],
        ['11_point_sur_forest', 'point_sur', -138.1, -147.9],
      ]
      for (const [fname, sid, x, z] of hwyViews) {
        await page.evaluate(([s, px, pz]) => window.storyDebug.goStretch(s, px, pz), [sid, x, z])
        await waitSettled(page, (s) => s.activeScene === 'big_sur' && s.stretch === sid && !s.changing)
        await sleep(1500)
        await page.evaluate(([px, pz]) => window.storyDebug.lookAt(px, pz, 65, 24), [x, z])
        await shoot(fname)
      }
    }
  } finally {
    await sess.close()
  }
}

if (outJson) writeFileSync(outJson, JSON.stringify(report, null, 2))
server.close()
