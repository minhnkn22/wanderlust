// Playwright memory profiler for the story's 3-stretch Highway 1 road in Chrome.
// Reports Tab + GPU footprint (macOS `footprint -p` + top dirty categories), WASM linear memory
// (allocated, non-zero committed, and every grow event), Emscripten MEMFS contents, JS heap,
// WebGL2 textures (by format & top 20 largest), buffers, renderbuffers, programs, and extensions.
//
// Usage:
//   node places/bixby/tools/road_memory.mjs --page PAGE --out OUT [--dpr 2] [--shots DIR] [--port 8033]

import { createServer } from 'node:http'
import { spawnSync } from 'node:child_process'
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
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
const arg = (flag, fallback) => {
  const i = args.indexOf(flag)
  return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback
}
const pageDir = arg('--page', '')
const outDir = arg('--out', '')
const port = Number(arg('--port', '8033'))
const dpr = Number(arg('--dpr', '2'))
const mode = arg('--mode', 'road')
const speedMph = Number(arg('--speed', '55'))
const approachM = Number(arg('--approach', speedMph >= 90 ? '1200' : '700'))
const onlyJoins = arg('--joins', '') ? new Set(arg('--joins', '').split(',').map((s) => s.trim()).filter(Boolean)) : null
const arriveS = Number(arg('--arrive', '0'))
const whole = args.includes('--whole')
const probe = arg('--probe', '') ? arg('--probe', '').split(',').map(Number) : null
const probeOff = arg('--probe-off', '') ? arg('--probe-off', '').split(',') : []
const shotPrefix = arg('--shots', '') // e.g. ~/Wanderlust-native/work/neon/ground/before
const atum = process.env.ATUM ?? join(homedir(), 'anka-world')
if (!pageDir || !outDir) {
  console.error('Usage: node road_memory.mjs --page PAGE --out OUT [--dpr 2] [--shots PREFIX]')
  process.exit(2)
}
mkdirSync(outDir, { recursive: true })
if (shotPrefix) mkdirSync(join(shotPrefix, '..'), { recursive: true })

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
      cats.push({ cat: m[8].trim(), dirtyMB: +(parseBytes(m[1], m[2]) / 1048576).toFixed(1), cleanMB: +(parseBytes(m[3], m[4]) / 1048576).toFixed(1), regions: Number(m[7]) })
    }
  }
  cats.sort((a, b) => b.dirtyMB - a.dirtyMB)
  return { pid, footprintMB: fpMB, top: cats.slice(0, 10) }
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
    tab: renderer ? { rssMB: renderer.rssMB, ...rFp } : null,
    gpu: gpu ? { rssMB: gpu.rssMB, ...gFp } : null,
    combinedFootprintMB: +((rFp?.footprintMB ?? 0) + (gFp?.footprintMB ?? 0)).toFixed(1),
  }
}

const INIT = () => {
  const t0 = performance.now()
  const sec = () => +((performance.now() - t0) / 1000).toFixed(2)
  const M = (window.__mem = {
    phase: 'boot',
    wasmMems: [],
    wasmGrows: [],
    gl: { textures: new Map(), buffers: new Map(), rbs: new Map(), programs: new Set(), shaders: new Set(), nextId: 1, exts: {}, linkStalls: [] },
    frames: [],
    slowFrames: [],
  })
  let last = 0
  const tick = (t) => {
    if (last) {
      const dt = t - last
      M.frames.push(dt)
      if (dt > 50) M.slowFrames.push({ t: sec(), phase: M.phase, ms: +dt.toFixed(1) })
    }
    last = t
    requestAnimationFrame(tick)
  }
  requestAnimationFrame(tick)

  // Track WebAssembly.Memory & grow()
  const seen = new WeakSet()
  const addMem = (m, label) => { if (m && !seen.has(m)) { seen.add(m); M.wasmMems.push({ m, label, initMB: +(m.buffer.byteLength / 1048576).toFixed(1) }) } }
  const OrigMem = WebAssembly.Memory
  WebAssembly.Memory = function (d) { const m = new OrigMem(d); addMem(m, 'new'); return m }
  WebAssembly.Memory.prototype = OrigMem.prototype
  const origGrow = OrigMem.prototype.grow
  OrigMem.prototype.grow = function (delta) {
    const before = this.buffer.byteLength
    const ret = origGrow.call(this, delta)
    const after = this.buffer.byteLength
    M.wasmGrows.push({ t: sec(), phase: M.phase, beforeMB: +(before / 1048576).toFixed(1), afterMB: +(after / 1048576).toFixed(1), deltaMB: +((after - before) / 1048576).toFixed(1) })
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

  // Capture Emscripten FS when Godot calls FS.createDataFile or FS.mkdirTree
  const FMT = {
    0x1906: ['ALPHA', 1], 0x1907: ['RGB', 3], 0x1908: ['RGBA', 4], 0x1909: ['L8', 1], 0x190A: ['LA8', 2], 0x1902: ['DEPTH', 4], 0x84F9: ['DEPTH_STENCIL', 4],
    0x8229: ['R8', 1], 0x822B: ['RG8', 2], 0x8051: ['RGB8', 3], 0x8058: ['RGBA8', 4], 0x8C41: ['SRGB8', 3], 0x8C43: ['SRGB8_A8', 4],
    0x8C3A: ['R11F_G11F_B10F', 4], 0x8C3D: ['RGB9_E5', 4], 0x8059: ['RGB10_A2', 4],
    0x822D: ['R16F', 2], 0x822F: ['RG16F', 4], 0x881B: ['RGB16F', 6], 0x881A: ['RGBA16F', 8],
    0x822E: ['R32F', 4], 0x8230: ['RG32F', 8], 0x8815: ['RGB32F', 12], 0x8814: ['RGBA32F', 16],
    0x81A5: ['DEPTH16', 2], 0x81A6: ['DEPTH24', 4], 0x8CAC: ['DEPTH32F', 4], 0x88F0: ['D24S8', 4], 0x8CAD: ['D32FS8', 8],
    0x83F0: ['DXT1_RGB', 0.5], 0x83F1: ['DXT1_RGBA', 0.5], 0x83F2: ['DXT3', 1], 0x83F3: ['DXT5', 1],
    0x8C4C: ['SRGB_DXT1', 0.5], 0x8C4D: ['SRGB_DXT1_A', 0.5], 0x8C4E: ['SRGB_DXT3', 1], 0x8C4F: ['SRGB_DXT5', 1],
    0x8DBB: ['RGTC1', 0.5], 0x8DBD: ['RGTC2', 1],
    0x8E8C: ['BPTC_RGBA', 1], 0x8E8D: ['SRGB_BPTC_RGBA', 1], 0x8E8E: ['BPTC_SF', 1], 0x8E8F: ['BPTC_UF', 1],
    0x9274: ['ETC2_RGB', 0.5], 0x9278: ['ETC2_RGBA', 1], 0x93B0: ['ASTC_4x4', 1],
  }
  const fmtInfo = (f) => FMT[f] ?? [`0x${(f >>> 0).toString(16)}`, 4]
  const bytes2D = (w, h, bpp, layers = 1, mips = 1) => {
    let sum = 0
    for (let i = 0; i < Math.max(1, mips); i++) {
      const mw = Math.max(1, w >> i), mh = Math.max(1, h >> i)
      sum += bpp < 1 ? Math.ceil(mw / 4) * Math.ceil(mh / 4) * 8 * layers : (bpp === 1 && w >= 4 && h >= 4 ? mw * mh * bpp * layers : mw * mh * bpp * layers)
    }
    return Math.round(sum)
  }

  const gl = WebGL2RenderingContext.prototype
  const boundTex = new WeakMap(), boundBuf = new WeakMap(), boundRb = new WeakMap()
  const activeUnit = new WeakMap()
  const getBoundTex = (ctx, target) => {
    const u = activeUnit.get(ctx) ?? 0
    const t = target >= 0x8515 && target <= 0x851A ? 0x8513 : target
    return boundTex.get(ctx)?.get(`${u}:${t}`)
  }
  const origActive = gl.activeTexture
  gl.activeTexture = function (u) { activeUnit.set(this, u - 0x84C0); return origActive.call(this, u) }
  const origBindTex = gl.bindTexture
  gl.bindTexture = function (t, o) {
    let m = boundTex.get(this); if (!m) { m = new Map(); boundTex.set(this, m) }
    m.set(`${activeUnit.get(this) ?? 0}:${t}`, o)
    return origBindTex.call(this, t, o)
  }
  const origCreateTex = gl.createTexture
  gl.createTexture = function () {
    const o = origCreateTex.call(this)
    if (o) M.gl.textures.set(o, { id: M.gl.nextId++, phase: M.phase, w: 0, h: 0, d: 1, fmt: '?', bpp: 4, bytes: 0, mips: 1, target: '' })
    return o
  }
  const origDelTex = gl.deleteTexture
  gl.deleteTexture = function (o) { M.gl.textures.delete(o); return origDelTex.call(this, o) }

  const setTex = (ctx, target, level, internalFormat, w, h, d, forcedBytes = 0) => {
    const o = getBoundTex(ctx, target)
    const rec = o && M.gl.textures.get(o)
    if (!rec) return
    const [fn, bpp] = fmtInfo(internalFormat)
    const isCube = target === 0x8513 || (target >= 0x8515 && target <= 0x851A)
    const layers = isCube ? 6 : Math.max(1, d)
    if (level === 0) {
      rec.w = w; rec.h = h; rec.d = layers; rec.fmt = fn; rec.bpp = bpp; rec.target = isCube ? 'CUBE' : (d > 1 ? '2D_ARR' : '2D')
      rec.levels = new Map()
    }
    rec.levels ??= new Map()
    const face = (target >= 0x8515 && target <= 0x851A) ? target - 0x8515 : 0
    const lvlBytes = forcedBytes || Math.round(w * h * (isCube ? 1 : layers) * bpp)
    rec.levels.set(`${face}:${level}`, lvlBytes)
    let total = 0
    for (const v of rec.levels.values()) total += v
    rec.bytes = total
    rec.mips = Math.max(rec.mips, level + 1)
  }

  const origTexStorage2D = gl.texStorage2D
  gl.texStorage2D = function (target, levels, fmt, w, h) {
    const o = getBoundTex(this, target), rec = o && M.gl.textures.get(o)
    if (rec) {
      const [fn, bpp] = fmtInfo(fmt), isCube = target === 0x8513
      rec.w = w; rec.h = h; rec.d = isCube ? 6 : 1; rec.fmt = fn; rec.bpp = bpp; rec.mips = levels; rec.target = isCube ? 'CUBE' : '2D'
      rec.bytes = bytes2D(w, h, bpp, rec.d, levels)
    }
    return origTexStorage2D.apply(this, arguments)
  }
  const origTexStorage3D = gl.texStorage3D
  gl.texStorage3D = function (target, levels, fmt, w, h, d) {
    const o = getBoundTex(this, target), rec = o && M.gl.textures.get(o)
    if (rec) {
      const [fn, bpp] = fmtInfo(fmt)
      rec.w = w; rec.h = h; rec.d = d; rec.fmt = fn; rec.bpp = bpp; rec.mips = levels; rec.target = '2D_ARR'
      rec.bytes = bytes2D(w, h, bpp, d, levels)
    }
    return origTexStorage3D.apply(this, arguments)
  }
  const origTexImg2D = gl.texImage2D
  gl.texImage2D = function (target, level, fmt, w, h) {
    if (arguments.length >= 9) setTex(this, target, level, fmt, w, h, 1)
    return origTexImg2D.apply(this, arguments)
  }
  const origTexImg3D = gl.texImage3D
  gl.texImage3D = function (target, level, fmt, w, h, d) {
    if (arguments.length >= 10) setTex(this, target, level, fmt, w, h, d)
    return origTexImg3D.apply(this, arguments)
  }
  const origComp2D = gl.compressedTexImage2D
  gl.compressedTexImage2D = function (target, level, fmt, w, h, border, data, srcOffset, srcLen) {
    const bpe = data?.BYTES_PER_ELEMENT ?? 1
    const sz = typeof srcLen === 'number' && srcLen > 0 ? srcLen * bpe : (typeof data === 'number' ? data : (data?.byteLength ?? 0))
    setTex(this, target, level, fmt, w, h, 1, sz)
    return origComp2D.apply(this, arguments)
  }
  const origComp3D = gl.compressedTexImage3D
  gl.compressedTexImage3D = function (target, level, fmt, w, h, d, border, data, srcOffset, srcLen) {
    const bpe = data?.BYTES_PER_ELEMENT ?? 1
    const sz = typeof srcLen === 'number' && srcLen > 0 ? srcLen * bpe : (typeof data === 'number' ? data : (data?.byteLength ?? 0))
    setTex(this, target, level, fmt, w, h, d, sz)
    return origComp3D.apply(this, arguments)
  }
  const origGenMip = gl.generateMipmap
  gl.generateMipmap = function (target) {
    const o = getBoundTex(this, target), rec = o && M.gl.textures.get(o)
    if (rec && rec.w > 0 && rec.h > 0) {
      const mips = Math.floor(Math.log2(Math.max(rec.w, rec.h))) + 1
      rec.mips = mips
      rec.bytes = bytes2D(rec.w, rec.h, rec.bpp, rec.d, mips)
    }
    return origGenMip.apply(this, arguments)
  }

  // Buffers & renderbuffers
  const origBindBuf = gl.bindBuffer
  gl.bindBuffer = function (t, o) { let m = boundBuf.get(this); if (!m) { m = new Map(); boundBuf.set(this, m) } m.set(t, o); return origBindBuf.call(this, t, o) }
  const origCreateBuf = gl.createBuffer
  gl.createBuffer = function () { const o = origCreateBuf.call(this); if (o) M.gl.buffers.set(o, { id: M.gl.nextId++, phase: M.phase, bytes: 0, target: 0 }); return o }
  const origDelBuf = gl.deleteBuffer
  gl.deleteBuffer = function (o) { M.gl.buffers.delete(o); return origDelBuf.call(this, o) }
  const origBufData = gl.bufferData
  gl.bufferData = function (t, src, usage, srcOffset, len) {
    const o = boundBuf.get(this)?.get(t), rec = o && M.gl.buffers.get(o)
    if (rec) {
      rec.target = t
      const bpe = src?.BYTES_PER_ELEMENT ?? 1
      rec.bytes = typeof src === 'number' ? src : (typeof len === 'number' && len > 0 ? len * bpe : (src?.byteLength ?? 0))
    }
    return origBufData.apply(this, arguments)
  }

  const origBindRb = gl.bindRenderbuffer
  gl.bindRenderbuffer = function (t, o) { boundRb.set(this, o); return origBindRb.call(this, t, o) }
  const origCreateRb = gl.createRenderbuffer
  gl.createRenderbuffer = function () { const o = origCreateRb.call(this); if (o) M.gl.rbs.set(o, { id: M.gl.nextId++, phase: M.phase, bytes: 0, fmt: '?', w: 0, h: 0, samples: 1 }); return o }
  const origDelRb = gl.deleteRenderbuffer
  gl.deleteRenderbuffer = function (o) { M.gl.rbs.delete(o); return origDelRb.call(this, o) }
  const origRbStor = gl.renderbufferStorage
  gl.renderbufferStorage = function (t, fmt, w, h) {
    const o = boundRb.get(this), rec = o && M.gl.rbs.get(o)
    if (rec) { const [fn, bpp] = fmtInfo(fmt); rec.fmt = fn; rec.w = w; rec.h = h; rec.samples = 1; rec.bytes = w * h * bpp }
    return origRbStor.apply(this, arguments)
  }
  const origRbMS = gl.renderbufferStorageMultisample
  gl.renderbufferStorageMultisample = function (t, samples, fmt, w, h) {
    const o = boundRb.get(this), rec = o && M.gl.rbs.get(o)
    if (rec) { const [fn, bpp] = fmtInfo(fmt); rec.fmt = fn; rec.w = w; rec.h = h; rec.samples = Math.max(1, samples); rec.bytes = w * h * bpp * rec.samples }
    return origRbMS.apply(this, arguments)
  }

  const origCreateProg = gl.createProgram
  gl.createProgram = function () { const o = origCreateProg.call(this); if (o) M.gl.programs.add(o); return o }
  const origDelProg = gl.deleteProgram
  gl.deleteProgram = function (o) { M.gl.programs.delete(o); return origDelProg.call(this, o) }
  const origLinkProg = gl.linkProgram
  gl.linkProgram = function (p) {
    const t0 = performance.now()
    const r = origLinkProg.call(this, p)
    const dt = performance.now() - t0
    if (dt >= 5) M.gl.linkStalls.push({ t: sec(), phase: M.phase, ms: +dt.toFixed(1), programs: M.gl.programs.size })
    return r
  }

  // Check compressed texture extensions on first webgl2 context
  const origGetCtx = HTMLCanvasElement.prototype.getContext
  HTMLCanvasElement.prototype.getContext = function (k, o) {
    const ctx = origGetCtx.call(this, k, o)
    if (k === 'webgl2' && ctx && !M.gl.checkedExt) {
      M.gl.checkedExt = true
      for (const name of ['WEBGL_compressed_texture_s3tc', 'WEBGL_compressed_texture_s3tc_srgb', 'EXT_texture_compression_bptc', 'EXT_texture_compression_rgtc', 'WEBGL_compressed_texture_etc', 'WEBGL_compressed_texture_astc', 'KHR_parallel_shader_compile']) {
        M.gl.exts[name] = Boolean(ctx.getExtension(name))
      }
      M.gl.maxTexSize = ctx.getParameter(ctx.MAX_TEXTURE_SIZE)
    }
    return ctx
  }

  window.__memSnapshot = () => {
    // WASM non-zero 4KB pages
    const wasm = M.wasmMems.map(({ m, label, initMB }) => {
      const buf = m.buffer
      const u32 = new Uint32Array(buf)
      let nonZeroPages = 0
      const pageInts = 1024 // 4096 bytes
      for (let off = 0; off < u32.length; off += pageInts) {
        for (let k = 0; k < pageInts; k += 8) {
          if (u32[off + k] !== 0) { nonZeroPages++; break }
        }
      }
      return { label, initMB, allocMB: +(buf.byteLength / 1048576).toFixed(1), committedMB: +((nonZeroPages * 4096) / 1048576).toFixed(1) }
    })
    const texList = [...M.gl.textures.values()].filter((t) => t.bytes > 0).sort((a, b) => b.bytes - a.bytes)
    const texByFmt = {}
    let texTotal = 0
    for (const t of texList) { texTotal += t.bytes; texByFmt[t.fmt] = (texByFmt[t.fmt] ?? 0) + t.bytes }
    for (const k of Object.keys(texByFmt)) texByFmt[k] = +(texByFmt[k] / 1048576).toFixed(1)
    let bufTotal = 0, rbTotal = 0
    const bufByPhase = {}
    const bufByTarget = {}
    const bufList = []
    for (const b of M.gl.buffers.values()) {
      bufTotal += b.bytes
      if (b.bytes > 0) {
        bufByPhase[b.phase] = (bufByPhase[b.phase] ?? 0) + b.bytes
        const tn = b.target === 0x8892 ? 'ARRAY' : b.target === 0x8893 ? 'ELEMENT' : b.target === 0x8A11 ? 'UNIFORM' : '0x' + b.target.toString(16)
        bufByTarget[tn] = (bufByTarget[tn] ?? 0) + b.bytes
        bufList.push(b)
      }
    }
    for (const k of Object.keys(bufByPhase)) bufByPhase[k] = +(bufByPhase[k] / 1048576).toFixed(1)
    for (const k of Object.keys(bufByTarget)) bufByTarget[k] = +(bufByTarget[k] / 1048576).toFixed(1)
    bufList.sort((a, b) => b.bytes - a.bytes)
    for (const r of M.gl.rbs.values()) rbTotal += r.bytes
    const rbList = [...M.gl.rbs.values()].filter((r) => r.bytes > 0).sort((a, b) => b.bytes - a.bytes)
    return {
      wasm,
      wasmGrowCount: M.wasmGrows.length,
      jsHeapMB: {
        used: +((performance.memory?.usedJSHeapSize ?? 0) / 1048576).toFixed(1),
        total: +((performance.memory?.totalJSHeapSize ?? 0) / 1048576).toFixed(1),
      },
      gl: {
        texCount: texList.length,
        texTotalMB: +(texTotal / 1048576).toFixed(1),
        texByFmt,
        topTextures: texList.slice(0, 20).map((t) => ({ id: t.id, phase: t.phase, target: t.target, size: `${t.w}x${t.h}${t.d > 1 ? 'x' + t.d : ''}`, mips: t.mips, fmt: t.fmt, mb: +(t.bytes / 1048576).toFixed(2) })),
        bufCount: M.gl.buffers.size,
        bufTotalMB: +(bufTotal / 1048576).toFixed(1),
        bufByPhase,
        bufByTarget,
        topBuffers: bufList.slice(0, 10).map((b) => ({ id: b.id, phase: b.phase, target: b.target === 0x8892 ? 'ARRAY' : b.target === 0x8893 ? 'ELEMENT' : '0x' + b.target.toString(16), mb: +(b.bytes / 1048576).toFixed(2) })),
        rbCount: rbList.length,
        rbTotalMB: +(rbTotal / 1048576).toFixed(1),
        rbs: rbList.slice(0, 8).map((r) => ({ phase: r.phase, size: `${r.w}x${r.h}`, samples: r.samples, fmt: r.fmt, mb: +(r.bytes / 1048576).toFixed(2) })),
        programs: M.gl.programs.size,
        linkStalls: M.gl.linkStalls.splice(0),
        ahead: window.atumAhead ? {
          all: window.atumAhead.all,
          done: window.atumAhead.done,
          taken: window.atumAhead.taken,
          waited: window.atumAhead.waited,
          hurried: window.atumAhead.hurried,
          missed: window.atumAhead.missed,
        } : null,
        exts: M.gl.exts,
        maxTexSize: M.gl.maxTexSize,
      },
      onwardPerf: (window.__onwardPerf || []).splice(0),
      slowFrames: M.slowFrames.splice(0),
    }
  }
}

const { handler } = await import(pathToFileURL(join(atum, 'tools/play/web/serve.mjs')))
const server = createServer(handler(pageDir))
await new Promise((r) => server.listen(port, '127.0.0.1', r))
const url = `http://127.0.0.1:${port}/`

const profileDir = mkdtempSync(join(tmpdir(), 'road-mem-'))
const context = await chromium.launchPersistentContext(profileDir, {
  viewport: { width: 1280, height: 720 },
  deviceScaleFactor: dpr,
  channel: 'chrome',
  headless: true,
  args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--enable-precise-memory-info', '--mute-audio'],
})
const page = context.pages()[0] ?? (await context.newPage())
const errors = []
const logs = []
let transferBytes = 0
page.on('console', (m) => { const t = m.text(); logs.push(t); if (/^(ERROR:|SCRIPT ERROR:)/.test(t) || m.type() === 'error') errors.push(t.slice(0, 300)) })
page.on('pageerror', (e) => errors.push('PAGEERROR: ' + String(e).slice(0, 300)))
page.on('response', (r) => { if (r.status() === 200) transferBytes += Number(r.headers()['content-length'] ?? 0) })
await page.addInitScript(INIT)
// The road without plants and roadside, to measure what both cost: story.gd, _bare_road().
if (args.includes('--bare')) {
  const what = args[args.indexOf('--bare') + 1]
  await page.addInitScript(['plants', 'roadside'].includes(what) ? `window.atumBare = '${what}'` : 'window.atumBare = true')
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
const getState = () => page.evaluate(() => window.storyState ?? null)
const setPhase = (p) => page.evaluate((ph) => { if (window.__mem) window.__mem.phase = ph }, p)
const waitIdle = async (pred, ms = 60000) => {
  const end = Date.now() + ms
  while (Date.now() < end) { const st = await getState(); if (pred(st)) return st; await sleep(250) }
  return await getState()
}
const snap = async (label) => {
  const st = await getState()
  // Read frames BEFORE sampleOs() so `footprint -p` CPU pause is never attributed to game frame times.
  const frames = await page.evaluate(() => {
    const f = window.__mem.frames.splice(0).sort((a, b) => a - b)
    if (!f.length) return { count: 0, medianMs: 0, p95Ms: 0, maxMs: 0, over100: 0, over50: 0 }
    return { count: f.length, medianMs: +f[f.length >> 1].toFixed(1), p95Ms: +f[Math.floor(f.length * 0.95)].toFixed(1), maxMs: +f[f.length - 1].toFixed(1), over100: f.filter((v) => v > 100).length, over50: f.filter((v) => v > 50).length }
  })
  const inPage = await page.evaluate(() => window.__memSnapshot())
  const os = sampleOs(profileDir)
  return { label, draws: st?.draws ?? 0, stretch: st?.stretch ?? '', stretches: st?.stretches ?? [], transferMB: +(transferBytes / 1048576).toFixed(1), frames, os, inPage }
}

const tStart = Date.now()
await page.goto(url, { waitUntil: 'commit' })
await page.waitForFunction(() => window.curtain === 'open' && window.storyState?.ready === true, null, { timeout: 90000 })
const readyMs = Date.now() - tStart
const stages = []

await setPhase('start_dewey')
await sleep(800)
stages.push(await snap('after_start'))

// Dismiss opening cards
await page.keyboard.press('Space')
await sleep(300)

if (mode === 'full' || mode === 'sm') {
  // Board car on Dewey St and drive 30 s through Santa Monica
  await setPhase('sm_drive')
  await page.evaluate(() => window.storyDebug?.walkToAnchor('sm/dewey', 'bay'))
  await sleep(400)
  await page.keyboard.press('KeyF')
  await sleep(6500)
  await page.evaluate(() => { window.__mem.frames = [] })
  await page.keyboard.press('KeyG')
  await sleep(30000)
  stages.push(await snap('sm_drive_30s'))

  // Move near Bubuey's so it streams and mounts
  await setPhase('sm_bubueys')
  await page.keyboard.press('KeyG')
  await sleep(200)
  await page.evaluate(() => window.storyDebug?.walkToAnchor('sm/bubueys', 'bay'))
  await sleep(1500)
  await waitIdle((st) => st?.drawn?.includes('sm/bubueys'), 25000)
  await sleep(4000)
  stages.push(await snap('sm_bubueys'))
}

if (mode === 'full-road') {
  // 75 km Highway 1 run across all stretches in road.json (south -> north: plaskett -> ... -> bixby),
  // driving at --speed mph (55 or 110) along the real Highway 1 lane across every join.
  const speedMps = speedMph * 0.44704
  const roadList = JSON.parse(readFileSync(join(process.cwd(), 'places/bixby/game/data/road.json'), 'utf8'))
  const northbound = [...roadList].reverse() // index 0 = plaskett, last = bixby
  let maxStretchesSeen = 0
  const trackStretches = (st) => {
    const n = st?.stretches?.length ?? 0
    if (n > maxStretchesSeen) maxStretchesSeen = n
  }
  await setPhase('enter_' + northbound[0].id)
  await page.evaluate(() => window.storyDebug?.jumpScene('big_sur'))
  let s = await waitIdle((st) => { trackStretches(st); return st?.activeScene === 'big_sur' && !st.changing && st.stretch === northbound[0].id }, 90000)
  if (!s.seated) { await page.keyboard.press('KeyF'); await sleep(6500) }
  await page.evaluate(() => { window.__mem.frames = []; window.__mem.slowFrames = []; window.__mem.gl.linkStalls = []; if (window.__onwardPerf) window.__onwardPerf.length = 0 })
  await sleep(1500)
  stages.push(await snap(`01_${northbound[0].id}`))

  for (let i = 0; i < northbound.length - 1; i++) {
    const cur = northbound[i]
    const nxt = northbound[i + 1]
    if (onlyJoins && !onlyJoins.has(nxt.id)) continue
    // Ensure we are on `cur` (when --joins skips earlier stretches).
    s = await getState()
    if (s?.stretch !== cur.id) {
      await setPhase(`seek_${cur.id}`)
      await page.evaluate(() => window.storyDebug?.cruise(0))
      await page.evaluate(([id]) => window.storyDebug?.goStretch(id, 0, 0), [cur.id])
      s = await waitIdle((st) => { trackStretches(st); return st?.stretch === cur.id && !st.changing }, 90000)
      await sleep(800)
    }
    // Clear frame/perf counters BEFORE placing before the join so eviction + full stretch streaming + crossing + dash are all measured.
    await setPhase(`join_${cur.id}_to_${nxt.id}`)
    await page.evaluate(() => { window.__mem.frames = []; window.__mem.slowFrames = []; window.__mem.gl.linkStalls = []; if (window.__onwardPerf) window.__onwardPerf.length = 0 })
    // --whole: as a player drives it, all the way without being set down before each join (75 km take 25 minutes at 110 mph).
    if (whole) await page.evaluate((v) => window.storyDebug?.cruise(v), speedMps)
    else await page.evaluate(([d, v]) => { window.storyDebug?.goBeforeJoin(d); window.storyDebug?.cruise(v) }, [approachM, speedMps])
    // Drive at constant speed across the join; track maxStretchesSeen every 150 ms.
    const crossEnd = Date.now() + (whole ? 600000 : 75000)
    let waitedGround = false
    let joinMaxStretches = 0
    const line = { t0: Date.now() }
    while (Date.now() < crossEnd) {
      s = await getState()
      trackStretches(s)
      const tl = +((Date.now() - line.t0) / 1000).toFixed(2)
      if (line.asked === undefined && s?.coming === nxt.id) line.asked = tl
      if (line.joined === undefined && s?.stretches?.includes(nxt.id)) line.joined = tl
      if (line.shown === undefined && s?.visibleStretches?.includes(nxt.id)) line.shown = tl
      if (s?.stretch === nxt.id) line.crossed = tl
      joinMaxStretches = Math.max(joinMaxStretches, s?.stretches?.length ?? 0)
      if (s?.waitedGround) waitedGround = true
      if (s?.stretch === nxt.id) break
      await sleep(arriveS > 0 ? 50 : 150)
    }
    let arrive = null
    if (arriveS > 0) console.log(`LINE ${nxt.id} ${speedMph}mph asked ${line.asked ?? '-'} joined ${line.joined ?? '-'} shown ${line.shown ?? '-'} crossed ${line.crossed ?? '-'} s after the start ${approachM} m before the join`)
    if (arriveS > 0 && s?.stretch === nxt.id) {
      // --arrive SECONDS: how long after the join the road's edge and the plants stand within 300 m of where the car came in (story.gd, "near:").
      // The car drives on for six seconds and then stands. Each number's time is when it last changed.
      const t0 = Date.now()
      await page.evaluate(() => window.storyDebug?._q('near:300'))
      const last = {}
      let driving = true
      while (Date.now() - t0 < (whole ? 6 : arriveS) * 1000) {
        const st = await getState()
        const t = +((Date.now() - t0) / 1000).toFixed(2)
        if (driving && t >= 6) { driving = false; await page.evaluate(() => window.storyDebug?.cruise(0)) }
        const now = { edge: st?.near?.edge ?? 0, ...(st?.near?.plants ?? {}) }
        for (const [k, v] of Object.entries(now)) {
          if (!last[k] || last[k].n !== v) last[k] = { n: v, t, first: last[k]?.first ?? (v > 0 ? t : null), all: last[k]?.all ?? [] }
          last[k].all.push([t, v])
        }
        await sleep(100)
      }
      // Plants near the eye are drawn in other forms as it moves, so their number wavers: `most` is when nine tenths of the last number stood.
      for (const v of Object.values(last)) { v.most = v.n > 0 ? v.all.find(([, n]) => n >= 0.9 * v.n)[0] : null; delete v.all }
      await page.evaluate(() => window.storyDebug?._q('near:0'))
      arrive = last
      console.log(`ARRIVE ${nxt.id} ${speedMph}mph ` + Object.entries(last).map(([k, v]) => `${k}=${v.n} first ${v.first ?? '-'} s most ${v.most ?? '-'} s last ${v.t} s`).join('; '))
    } else {
      // Keep driving 1.5 s into the new stretch so dash rebuild & any post-cross work finishes under measurement.
      await sleep(1500)
    }
    if (!whole) await page.evaluate(() => window.storyDebug?.cruise(0))
    if (probe && shotPrefix) {
      // Who draws what stands at --probe U,V of the picture (story.gd, "ray:"): the pieces on that ray at once and every half second for five,
      // with a picture each time; then each piece named by --probe-off (a part of its path) hidden in turn, with a picture.
      await page.evaluate(() => window.storyDebug?._q('plain:1'))
      const seen = []
      for (let k = 0; k <= (probeOff.length ? 0 : 10); k++) {
        await page.evaluate(([u, v]) => { window.storyRay = null; window.storyDebug?._q(`ray:${u}:${v}`) }, probe)
        await sleep(k ? 450 : 120)
        seen.push({ t: k * 0.5, ray: await page.evaluate(() => window.storyRay) })
        await page.screenshot({ path: `${shotPrefix}_probe_${nxt.id}_${k}.png` })
      }
      const first = seen[0].ray?.pieces ?? []
      for (const part of probeOff) {
        const hit = first.filter((one) => one.path.includes(part))
        for (const one of hit) await page.evaluate((path) => window.storyDebug?._q('off:' + path), one.path)
        await sleep(150)
        await page.screenshot({ path: `${shotPrefix}_probe_${nxt.id}_off_${part.replace(/[^A-Za-z0-9]+/g, '_')}.png` })
        for (const one of hit) await page.evaluate((path) => window.storyDebug?._q('on:' + path), one.path)
        seen.push({ off: part, hidden: hit.map((one) => one.path) })
      }
      writeFileSync(`${shotPrefix}_probe_${nxt.id}.json`, JSON.stringify(seen, null, 1))
      await page.evaluate(() => window.storyDebug?._q('plain:0'))
    }
    const snapEntry = await snap(`${String(i + 2).padStart(2, '0')}_${nxt.id}`)
    snapEntry.speedMph = speedMph
    snapEntry.waitedGround = waitedGround
    snapEntry.maxStretches = joinMaxStretches
    snapEntry.crossed = s?.stretch === nxt.id
    if (arrive) snapEntry.arrive = arrive
    stages.push(snapEntry)
    if (shotPrefix) {
      // As the player has it a moment after the join: the game's own view, its panels off.
      await page.evaluate(() => window.storyDebug?._q('plain:1'))
      await sleep(300)
      await page.screenshot({ path: `${shotPrefix}_chase_${nxt.id}.png` })
      // And four seconds on, when what arrives late at this speed has arrived.
      await sleep(4000)
      await page.screenshot({ path: `${shotPrefix}_chase4_${nxt.id}.png` })
      await page.evaluate(() => window.storyDebug?._q('plain:0'))
    }
    if (shotPrefix && nxt.id === 'point_sur') {
      await page.evaluate(() => window.storyDebug?.look?.(276, 130, 400, -1124, 60, 0))
      await sleep(1200)
      await page.screenshot({ path: `${shotPrefix}_far_hill.png` })
      await page.evaluate(() => window.storyDebug?.look?.())
      await sleep(300)
    }
    if (shotPrefix && nxt.id === 'bixby') {
      for (const [name, c] of [
        ['verge', [-32, 87.9, -157, 30, 85.5, -112]],
        ['cliff', [-13, 88.5, -118, 70, 66, -10]],
        ['steep_bank', [74, 46.6, -957, 20, 48, -890]],
      ]) {
        await page.evaluate((a) => window.storyDebug?.look?.(...a), c)
        await sleep(1200)
        await page.screenshot({ path: `${shotPrefix}_${name}.png` })
      }
      await page.evaluate(() => window.storyDebug?.look?.())
      await sleep(300)
    }
  }

  // Final eviction check north of Bixby Bridge (when bixby was reached).
  if (!onlyJoins || onlyJoins.has('bixby')) {
    await setPhase('evict_final_bixby')
    await page.evaluate(() => window.storyDebug?.goPoint(187.3, -1660.0, 0))
    await waitIdle((st) => st?.stretches?.length === 1 && st.stretches[0] === 'bixby', 20000)
    await sleep(2500)
    stages.push(await snap('final_bixby_evicted'))
  }
  console.log(`maxStretchesSeen=${maxStretchesSeen}`)
}

if (mode === 'views') {
  // Stills of every stretch from where --views FILE.json says (as sources/road/views/views.json: {stretch: [{id, eye, look}]}, here those
  // whose id begins with --only, "drive_" untold), at --hour, into --shots PREFIX_STRETCH_ID.png. One travel for each stretch.
  const book = JSON.parse(readFileSync(arg('--views', ''), 'utf8'))
  const begins = arg('--only', 'drive_')
  const hour = Number(arg('--hour', '14'))
  const roadList = JSON.parse(readFileSync(join(process.cwd(), 'places/bixby/game/data/road.json'), 'utf8'))
  await page.evaluate(() => window.storyDebug?.jumpScene('big_sur'))
  let s = await waitIdle((st) => st?.activeScene === 'big_sur' && !st.changing && !!st.stretch, 90000)
  await page.evaluate((h) => window.storyDebug?.setHour(h), hour)
  for (const row of [...roadList].reverse()) {
    if (onlyJoins && !onlyJoins.has(row.id)) continue
    const views = (book[row.id] ?? []).filter((v) => v.id.startsWith(begins) && v.eye)
    for (const [n, view] of views.entries()) {
      await setPhase(`view_${row.id}_${view.id}`)
      // The car stands some metres behind the eye, so that the picture is the road's and not the dashboard's.
      const back = Math.hypot(view.look[0] - view.eye[0], view.look[2] - view.eye[2]) || 1
      const px = view.eye[0] - (view.look[0] - view.eye[0]) / back * 14, pz = view.eye[2] - (view.look[2] - view.eye[2]) / back * 14
      if (n === 0) await page.evaluate(([id, x, z]) => window.storyDebug?.goStretch(id, x, z), [row.id, px, pz])
      else await page.evaluate(([x, z]) => window.storyDebug?.goPoint(x, z, 0), [px, pz])
      await sleep(700)
      s = await waitIdle((st) => st?.stretch === row.id && !st.changing, 90000)
      // Until what streams in around the new place is there.
      await sleep(n === 0 ? 6000 : 9000)
      await page.evaluate((a) => window.storyDebug?.look?.(...a), [...view.eye, ...view.look])
      await sleep(2500)
      await page.evaluate(() => window.storyDebug?._q('plain:1'))
      await sleep(300)
      if (shotPrefix) await page.screenshot({ path: `${shotPrefix}_${row.id}_${view.id}.png` })
      await page.evaluate(() => window.storyDebug?._q('plain:0'))
      await page.evaluate((a) => window.storyDebug?.look?.(...a), [...view.eye, ...view.look])
      await sleep(500)
      const seen = (await getState())?.draws ?? 0
      // What each part of the road's life costs there.
      const parts = {}
      for (const part of ['trees', 'scrub', 'under', 'roadside']) {
        await page.evaluate((p) => window.storyDebug?._q('hide:' + p), part)
        await sleep(400)
        parts[part] = seen - ((await getState())?.draws ?? 0)
      }
      await page.evaluate(() => window.storyDebug?._q('hide:'))
      await page.evaluate(() => window.storyDebug?.look?.())
      await page.evaluate(() => window.storyDebug?.look?.())
      const got = await snap(`${row.id}_${view.id}`)
      got.draws = seen
      got.parts = parts
      got.onStretch = s?.stretch === row.id
      stages.push(got)
    }
  }
}

if (mode === 'road' || mode === 'full') {
// Jump into Big Sur and position on point_sur (handles both 3-stretch point_sur and 15-stretch plaskett start)
await setPhase('enter_point_sur')
await page.evaluate(() => window.storyDebug?.jumpScene('big_sur'))
let s = await waitIdle((st) => st?.activeScene === 'big_sur' && !st.changing && !!st.stretch, 75000)
if (s.stretch !== 'point_sur') {
  await page.evaluate(() => window.storyDebug?.goStretch('point_sur', 1490.0, 876.0))
  s = await waitIdle((st) => st?.stretch === 'point_sur' && !st.changing, 75000)
}
if (!s.seated) { await page.keyboard.press('KeyF'); await sleep(6500) }
await setPhase('drive_point_sur')
await page.keyboard.press('KeyG')
await sleep(1000)
await page.evaluate(() => { window.__mem.frames = [] })
await sleep(6000)
stages.push(await snap('stretch_1_point_sur'))

// Optional fixed ground comparison still in point_sur (far hill: sur_coast)
if (shotPrefix) {
  await page.evaluate(() => window.storyDebug?.look?.(276, 130, 400, -1124, 60, 0))
  await sleep(1200)
  await page.screenshot({ path: `${shotPrefix}_far_hill.png` })
  await page.evaluate(() => window.storyDebug?.look?.())
  await sleep(300)
}

// Cross into little_sur
await setPhase('stream_little_sur')
await page.evaluate(() => window.storyDebug?.goPoint(-1386.4, -2120.0, 0))
await sleep(1200)
s = await waitIdle((st) => st.stretches?.includes('little_sur'), 40000)
await page.evaluate(() => { window.__mem.frames = [] })
if (!s.itself) await page.keyboard.press('KeyG')
s = await waitIdle((st) => st.stretch === 'little_sur', 30000)
await sleep(5000)
stages.push(await snap('stretch_2_little_sur'))

// Cross into bixby
await setPhase('stream_bixby')
await page.evaluate(() => window.storyDebug?.goPoint(-848.0, -1740.0, 0))
await sleep(1200)
s = await waitIdle((st) => st.stretches?.includes('bixby'), 40000)
await page.evaluate(() => { window.__mem.frames = [] })
if (!s.itself) await page.keyboard.press('KeyG')
s = await waitIdle((st) => st.stretch === 'bixby', 30000)
await sleep(4000)
stages.push(await snap('stretch_3_bixby_after_cross'))

// Fixed ground comparison stills in bixby (verge, cliff, steep bank)
if (shotPrefix) {
  for (const [name, c] of [
    ['verge', [-32, 87.9, -157, 30, 85.5, -112]],
    ['cliff', [-13, 88.5, -118, 70, 66, -10]],
    ['steep_bank', [74, 46.6, -957, 20, 48, -890]],
  ]) {
    await page.evaluate((a) => window.storyDebug?.look?.(...a), c)
    await sleep(1200)
    await page.screenshot({ path: `${shotPrefix}_${name}.png` })
  }
  await page.evaluate(() => window.storyDebug?.look?.())
  await sleep(300)
}

// Evict little_sur by moving north of Bixby Bridge
await setPhase('evict_to_bixby')
await page.evaluate(() => window.storyDebug?.goPoint(187.3, -1660.0, 0))
s = await waitIdle((st) => st.stretches?.length === 1 && st.stretches[0] === 'bixby', 15000)
await sleep(2500)
stages.push(await snap('stretch_3_bixby_evicted'))
}

const wasmGrows = await page.evaluate(() => window.__mem.wasmGrows)
const report = { dpr, readyMs, wasmGrows, stages, errors, logs: logs.filter((l) => /STORY|SCENE|DASH|MEMFS|SLOW_/.test(l)) }
writeFileSync(join(outDir, 'profile.json'), JSON.stringify(report, null, 2))

// Print concise summary to stdout
console.log(`readyMs=${readyMs} dpr=${dpr} speed=${speedMph}mph errors=${errors.length}`)
console.log('exts:', JSON.stringify(stages[0]?.inPage?.gl?.exts), 'maxTexSize:', stages[0]?.inPage?.gl?.maxTexSize)
for (const st of stages) {
  const w = st.inPage.wasm[0] ?? {}
  const ah = st.inPage.gl.ahead
  const ahStr = ah ? ` missed=${ah.missed} waited=${ah.waited}` : ''
  const xtra = st.crossed !== undefined ? ` cross=${st.crossed} waitG=${st.waitedGround} maxS=${st.maxStretches}` : ''
  console.log(`${st.label} [${st.stretches.join('+')}]: tab=${st.os.tab?.footprintMB}MB gpu=${st.os.gpu?.footprintMB}MB sum=${st.os.combinedFootprintMB}MB | wasm=${w.allocMB}/${w.committedMB}MB js=${st.inPage.jsHeapMB.used}MB | glTex=${st.inPage.gl.texTotalMB}MB(${st.inPage.gl.texCount}) glBuf=${st.inPage.gl.bufTotalMB}MB draws=${st.draws}${st.parts ? '(' + Object.entries(st.parts).map(([k, v]) => k + ' ' + v).join(', ') + ')' : ''} prog=${st.inPage.gl.programs}${ahStr} | frames=${st.frames.medianMs}/${st.frames.p95Ms}/${st.frames.maxMs}ms(>100:${st.frames.over100} >50:${st.frames.over50} of ${st.frames.count})${xtra}`)
  if (st.inPage.gl.linkStalls?.length) {
    console.log(`    linkStalls: ${st.inPage.gl.linkStalls.map((s) => `${s.phase}:${s.ms}ms`).join(', ')}`)
  }
  for (const perf of st.inPage.onwardPerf || []) {
    const parts = Object.entries(perf.parts || {}).sort((a, b) => b[1].max_ms - a[1].max_ms).map(([k, v]) => `${k}:${v.max_ms.toFixed(1)}ms(${v.total_ms.toFixed(0)}/${v.calls})`).join(' ')
    console.log(`    onward[${perf.id}]: ${parts}`)
  }
}
console.log('WASM grows:', wasmGrows.map((g) => `${g.phase}:${g.beforeMB}->${g.afterMB}(+${g.deltaMB})`).join(', '))
for (const st of stages) {
  console.log(`  [${st.label}] texByFmt=${JSON.stringify(st.inPage.gl.texByFmt)} bufByTarget=${JSON.stringify(st.inPage.gl.bufByTarget)} bufByPhase=${JSON.stringify(st.inPage.gl.bufByPhase)}`)
}
const lastSt = stages.at(-1)
console.log('Top Tab categories at last:', JSON.stringify(lastSt?.os?.tab?.top?.slice(0, 6)))
console.log('Top GPU categories at last:', JSON.stringify(lastSt?.os?.gpu?.top?.slice(0, 6)))

const closed = await Promise.race([context.close().then(() => true), sleep(10000).then(() => false)])
if (!closed) spawnSync('pkill', ['-9', '-f', profileDir])
server.close()
rmSync(profileDir, { recursive: true, force: true })
process.exit(errors.length ? 1 : 0)
