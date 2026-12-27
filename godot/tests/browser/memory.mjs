// node godot/tests/browser/memory.mjs PAGE OUT [seconds]: opens the browser build in Chrome,
// drives (default KEYS=g, SIZE=1470,830,2, 30 s after curtain opens), and reports memory at fixed
// moments: WASM linear memory (allocated & non-zero committed pages, plus growth events), JS heap,
// every alive WebGL texture / renderbuffer / buffer (by format, target, and top 20 largest with
// owner hints), and macOS process footprint (`footprint -p`) for the renderer and GPU processes.
//
// Env vars:
//   SIZE=1470,830,2   viewport width, height, deviceScaleFactor (default: owner's Retina window)
//   KEYS=g            keys pressed once the curtain opens (default: g = auto-drive)
//   FRESH=1           use a fresh temp Chrome profile (default: 1)
//   LIMIT=140         overall timeout in seconds
//   URL_=http://...   override page URL
import { spawnSync } from 'node:child_process'
import { createServer } from 'node:http'
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { homedir, tmpdir } from 'node:os'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'
import { createRequire } from 'node:module'
let chromium
try {
  ;({ chromium } = await import('playwright'))
} catch {
  const req = createRequire(join(homedir(), 'wanderlust/package.json'))
  ;({ chromium } = req('playwright'))
}

const [page_, out, secsStr = '30'] = process.argv.slice(2)
if (!page_ || !out) {
  console.error('Usage: node godot/tests/browser/memory.mjs PAGE OUT [seconds]')
  process.exit(2)
}
const secs = Number(secsStr)
const { handler } = await import(pathToFileURL(join(process.env.ATUM ?? '../anka-world', 'tools/play/web/serve.mjs')))
const KEYS = process.env.KEYS ?? 'g'
const FRESH = (process.env.FRESH ?? '1') !== '0'
const [wide, high, dense] = (process.env.SIZE ?? '1470,830,2').split(',').map(Number)
const limitMs = Number(process.env.LIMIT ?? 140) * 1000

const server = createServer(handler(page_))
server.listen(0, '127.0.0.1')
await new Promise((k) => server.once('listening', k))
const port = server.address().port
const url = process.env.URL_ ?? `http://127.0.0.1:${port}/`

const kept = FRESH ? mkdtempSync(join(tmpdir(), 'mem-')) : join(out, 'kept-mem')
mkdirSync(out, { recursive: true })

// --- macOS process discovery & footprint ---
function parseBytes(val, unit) {
  const n = parseFloat(val)
  const u = (unit || 'B').toUpperCase()
  if (u === 'GB' || u === 'G') return n * 1024 * 1024 * 1024
  if (u === 'MB' || u === 'M') return n * 1024 * 1024
  if (u === 'KB' || u === 'K') return n * 1024
  return n
}

function getChromePids(profileDir) {
  const r = spawnSync('ps', ['-axo', 'pid,ppid,rss,command'], { encoding: 'utf8', maxBuffer: 8 * 1024 * 1024 })
  const rows = []
  for (const line of (r.stdout || '').split('\n')) {
    const m = line.trim().match(/^(\d+)\s+(\d+)\s+(\d+)\s+(.*)$/)
    if (m) rows.push({ pid: Number(m[1]), ppid: Number(m[2]), rssKB: Number(m[3]), cmd: m[4] })
  }
  const main = rows.find((x) => x.cmd.includes(profileDir) && !x.cmd.includes('--type='))
  if (!main) return { main: null, renderers: [], gpu: null, others: [] }
  const tree = new Set([main.pid])
  let added = true
  while (added) {
    added = false
    for (const x of rows) {
      if (!tree.has(x.pid) && (tree.has(x.ppid) || x.cmd.includes(profileDir))) {
        tree.add(x.pid)
        added = true
      }
    }
  }
  const kids = rows.filter((x) => tree.has(x.pid) && x.pid !== main.pid)
  const renderers = kids.filter((x) => x.cmd.includes('--type=renderer'))
  const gpu = kids.find((x) => x.cmd.includes('--type=gpu-process')) ?? null
  const others = kids.filter((x) => !x.cmd.includes('--type=renderer') && !x.cmd.includes('--type=gpu-process'))
  return { main, renderers, gpu, others }
}

function measureFootprint(pid) {
  if (!pid) return null
  const r = spawnSync('footprint', ['-p', String(pid)], { encoding: 'utf8', timeout: 15000, maxBuffer: 8 * 1024 * 1024 })
  if (r.status !== 0 || !r.stdout) return { pid, error: (r.stderr || 'footprint failed').trim().slice(0, 120) }
  const text = r.stdout
  const mFoot = text.match(/Footprint:\s*([\d.]+)\s*([KMG]?B)/i)
  const footprintBytes = mFoot ? parseBytes(mFoot[1], mFoot[2]) : null
  const categories = []
  for (const line of text.split('\n')) {
    const m = line.match(/^\s*([\d.]+)\s+([KMG]?B)\s+([\d.]+)\s+([KMG]?B)\s+([\d.]+)\s+([KMG]?B)\s+(\d+)\s+(.+?)\s*$/)
    if (m) {
      const cat = m[8].trim()
      if (cat === 'TOTAL') continue
      categories.push({
        category: cat,
        dirtyMB: +(parseBytes(m[1], m[2]) / 1048576).toFixed(2),
        cleanMB: +(parseBytes(m[3], m[4]) / 1048576).toFixed(2),
        reclaimableMB: +(parseBytes(m[5], m[6]) / 1048576).toFixed(2),
        regions: Number(m[7]),
      })
    }
  }
  categories.sort((a, b) => b.dirtyMB - a.dirtyMB)
  return {
    pid,
    footprintMB: footprintBytes != null ? +(footprintBytes / 1048576).toFixed(1) : null,
    topCategories: categories.slice(0, 12),
  }
}

function measureOsProcesses(profileDir) {
  const procs = getChromePids(profileDir)
  // Pick the largest renderer (the active game tab).
  const sortedRenderers = [...procs.renderers].sort((a, b) => b.rssKB - a.rssKB)
  const renderer = sortedRenderers[0] ?? null
  const rendererFp = renderer ? measureFootprint(renderer.pid) : null
  const gpuFp = procs.gpu ? measureFootprint(procs.gpu.pid) : null
  const mainFp = procs.main ? measureFootprint(procs.main.pid) : null
  const rendererMB = rendererFp?.footprintMB ?? 0
  const gpuMB = gpuFp?.footprintMB ?? 0
  return {
    renderer: renderer ? { pid: renderer.pid, rssMB: +(renderer.rssKB / 1024).toFixed(1), ...rendererFp } : null,
    gpu: procs.gpu ? { pid: procs.gpu.pid, rssMB: +(procs.gpu.rssKB / 1024).toFixed(1), ...gpuFp } : null,
    browser: procs.main ? { pid: procs.main.pid, rssMB: +(procs.main.rssKB / 1024).toFixed(1), footprintMB: mainFp?.footprintMB ?? null } : null,
    rendererCount: procs.renderers.length,
    tabPlusGpuMB: +(rendererMB + gpuMB).toFixed(1),
  }
}

// --- In-page instrumentation injected BEFORE any page script (ahead.js, renderer.js, index.js) ---
const INIT_SCRIPT = () => {
  const t0 = performance.now()
  const sec = () => +((performance.now() - t0) / 1000).toFixed(2)
  const mem = (window.__mem = {
    phase: 'boot',
    recentNote: 'boot',
    wasmMemories: [],
    wasmGrows: [],
    copyToFS: [],
    decodedAudio: [],
    fetchSizes: [],
    frames: [],
    longFrames: [],
    gl: {
      contexts: 0,
      nextId: 1,
      textures: new Map(),
      renderbuffers: new Map(),
      buffers: new Map(),
      programs: new Set(),
      usedPrograms: new Set(),
      drawnPrograms: new Set(),
      shaders: new Set(),
      fboBindings: new Map(), // fbo -> Map(attachment -> {kind, obj})
      texCreated: 0,
      texDeleted: 0,
      bufCreated: 0,
      bufDeleted: 0,
      rbCreated: 0,
      rbDeleted: 0,
    },
  })

  // Track frames
  let lastFrame = 0
  const tick = (t) => {
    if (lastFrame) {
      const dt = t - lastFrame
      mem.frames.push(dt)
      if (dt > 100) mem.longFrames.push([+(lastFrame / 1000).toFixed(1), Math.round(dt)])
    }
    lastFrame = t
    requestAnimationFrame(tick)
  }
  requestAnimationFrame(tick)

  // Wrap WebAssembly.Memory & instantiate to capture WASM linear memory and every grow()
  const seenMem = new WeakSet()
  const trackMemory = (m, label) => {
    if (!m || seenMem.has(m)) return
    seenMem.add(m)
    mem.wasmMemories.push({ mem: m, label, createdAt: sec(), initialBytes: m.buffer.byteLength })
  }
  const OrigMemory = WebAssembly.Memory
  WebAssembly.Memory = function (desc) {
    const m = new OrigMemory(desc)
    trackMemory(m, 'new Memory')
    return m
  }
  WebAssembly.Memory.prototype = OrigMemory.prototype
  const origGrow = OrigMemory.prototype.grow
  OrigMemory.prototype.grow = function (delta) {
    const before = this.buffer.byteLength
    const ret = origGrow.call(this, delta)
    const after = this.buffer.byteLength
    mem.wasmGrows.push({
      t: sec(),
      phase: mem.phase,
      note: mem.recentNote,
      beforeMB: +(before / 1048576).toFixed(1),
      afterMB: +(after / 1048576).toFixed(1),
      deltaMB: +((after - before) / 1048576).toFixed(1),
    })
    return ret
  }
  const inspectExports = (res, label) => {
    const exp = res?.instance?.exports
    if (exp) {
      for (const [k, v] of Object.entries(exp)) {
        if (v instanceof OrigMemory) trackMemory(v, `${label}:${k}`)
      }
    }
    return res
  }
  const origInst = WebAssembly.instantiate
  WebAssembly.instantiate = function (...args) {
    const p = origInst.apply(this, args)
    return p && typeof p.then === 'function' ? p.then((r) => inspectExports(r, 'instantiate')) : inspectExports(p, 'instantiate')
  }
  if (WebAssembly.instantiateStreaming) {
    const origStream = WebAssembly.instantiateStreaming
    WebAssembly.instantiateStreaming = function (...args) {
      return origStream.apply(this, args).then((r) => inspectExports(r, 'instantiateStreaming'))
    }
  }

  // Track decoded WebAudio buffers
  if (typeof BaseAudioContext !== 'undefined') {
    const origDecode = BaseAudioContext.prototype.decodeAudioData
    BaseAudioContext.prototype.decodeAudioData = function (buf, ok, err) {
      const wrapOk = (ab) => {
        if (ab) mem.decodedAudio.push({ t: sec(), channels: ab.numberOfChannels, length: ab.length, rate: ab.sampleRate, bytes: ab.numberOfChannels * ab.length * 4 })
        if (ok) ok(ab)
      }
      const p = origDecode.call(this, buf, ok ? wrapOk : undefined, err)
      if (p && typeof p.then === 'function') {
        return p.then((ab) => {
          if (!ok && ab) mem.decodedAudio.push({ t: sec(), channels: ab.numberOfChannels, length: ab.length, rate: ab.sampleRate, bytes: ab.numberOfChannels * ab.length * 4 })
          return ab
        })
      }
      return p
    }
  }

  // Wrap fetch to record big fetches (programs.json, pieces, parts)
  const origFetch = window.fetch
  window.fetch = function (input, init) {
    const u = typeof input === 'string' ? input : input?.url ?? ''
    return origFetch.apply(this, arguments).then((resp) => {
      const len = Number(resp.headers?.get('content-length') || 0)
      if (len > 100000 || u.includes('programs.json') || u.includes('parts/')) {
        mem.fetchSizes.push({ t: sec(), url: u.split('/').slice(-2).join('/'), contentLength: len })
      }
      return resp
    })
  }

  // --- WebGL2 format tables ---
  const FMT = {
    // Unsized
    0x1906: ['ALPHA', 1],
    0x1907: ['RGB', 3],
    0x1908: ['RGBA', 4],
    0x1909: ['LUMINANCE', 1],
    0x190A: ['LUMINANCE_ALPHA', 2],
    0x1902: ['DEPTH_COMPONENT', 4],
    0x84F9: ['DEPTH_STENCIL', 4],
    // Sized 8-bit
    0x8229: ['R8', 1],
    0x8F94: ['R8_SNORM', 1],
    0x822B: ['RG8', 2],
    0x8F95: ['RG8_SNORM', 2],
    0x8051: ['RGB8', 3],
    0x8F96: ['RGB8_SNORM', 3],
    0x8058: ['RGBA8', 4],
    0x8F97: ['RGBA8_SNORM', 4],
    0x8C41: ['SRGB8', 3],
    0x8C43: ['SRGB8_ALPHA8', 4],
    // Packed
    0x8D62: ['RGB565', 2],
    0x8056: ['RGBA4', 2],
    0x8057: ['RGB5_A1', 2],
    0x8059: ['RGB10_A2', 4],
    0x906F: ['RGB10_A2UI', 4],
    0x8C3A: ['R11F_G11F_B10F', 4],
    0x8C3D: ['RGB9_E5', 4],
    // Float / half float
    0x822D: ['R16F', 2],
    0x822F: ['RG16F', 4],
    0x881B: ['RGB16F', 6],
    0x881A: ['RGBA16F', 8],
    0x822E: ['R32F', 4],
    0x8230: ['RG32F', 8],
    0x8815: ['RGB32F', 12],
    0x8814: ['RGBA32F', 16],
    // Integer
    0x8231: ['R8I', 1], 0x8232: ['R8UI', 1],
    0x8233: ['R16I', 2], 0x8234: ['R16UI', 2],
    0x8235: ['R32I', 4], 0x8236: ['R32UI', 4],
    0x8237: ['RG8I', 2], 0x8238: ['RG8UI', 2],
    0x8239: ['RG16I', 4], 0x823A: ['RG16UI', 4],
    0x823B: ['RG32I', 8], 0x823C: ['RG32UI', 8],
    0x8D8F: ['RGB8I', 3], 0x8D7D: ['RGB8UI', 3],
    0x8D89: ['RGB16I', 6], 0x8D77: ['RGB16UI', 6],
    0x8D83: ['RGB32I', 12], 0x8D71: ['RGB32UI', 12],
    0x8D8E: ['RGBA8I', 4], 0x8D7C: ['RGBA8UI', 4],
    0x8D88: ['RGBA16I', 8], 0x8D76: ['RGBA16UI', 8],
    0x8D82: ['RGBA32I', 16], 0x8D70: ['RGBA32UI', 16],
    // Depth / Stencil
    0x81A5: ['DEPTH_COMPONENT16', 2],
    0x81A6: ['DEPTH_COMPONENT24', 4],
    0x8CAC: ['DEPTH_COMPONENT32F', 4],
    0x88F0: ['DEPTH24_STENCIL8', 4],
    0x8CAD: ['DEPTH32F_STENCIL8', 8],
    0x8D48: ['STENCIL_INDEX8', 1],
    // Compressed S3TC / RGTC / BPTC / ETC2 / ASTC
    0x83F0: ['COMPRESSED_RGB_S3TC_DXT1', 0.5],
    0x83F1: ['COMPRESSED_RGBA_S3TC_DXT1', 0.5],
    0x83F2: ['COMPRESSED_RGBA_S3TC_DXT3', 1],
    0x83F3: ['COMPRESSED_RGBA_S3TC_DXT5', 1],
    0x8C4C: ['COMPRESSED_SRGB_S3TC_DXT1', 0.5],
    0x8C4D: ['COMPRESSED_SRGB_ALPHA_S3TC_DXT1', 0.5],
    0x8C4E: ['COMPRESSED_SRGB_ALPHA_S3TC_DXT3', 1],
    0x8C4F: ['COMPRESSED_SRGB_ALPHA_S3TC_DXT5', 1],
    0x8DBB: ['COMPRESSED_RED_RGTC1', 0.5],
    0x8DBC: ['COMPRESSED_SIGNED_RED_RGTC1', 0.5],
    0x8DBD: ['COMPRESSED_RG_RGTC2', 1],
    0x8DBE: ['COMPRESSED_SIGNED_RG_RGTC2', 1],
    0x8E8C: ['COMPRESSED_RGBA_BPTC_UNORM', 1],
    0x8E8D: ['COMPRESSED_SRGB_ALPHA_BPTC_UNORM', 1],
    0x8E8E: ['COMPRESSED_RGB_BPTC_SIGNED_FLOAT', 1],
    0x8E8F: ['COMPRESSED_RGB_BPTC_UNSIGNED_FLOAT', 1],
    0x9274: ['COMPRESSED_RGB8_ETC2', 0.5],
    0x9275: ['COMPRESSED_SRGB8_ETC2', 0.5],
    0x9276: ['COMPRESSED_RGB8_PUNCHTHROUGH_ALPHA1_ETC2', 0.5],
    0x9277: ['COMPRESSED_SRGB8_PUNCHTHROUGH_ALPHA1_ETC2', 0.5],
    0x9278: ['COMPRESSED_RGBA8_ETC2_EAC', 1],
    0x9279: ['COMPRESSED_SRGB8_ALPHA8_ETC2_EAC', 1],
    0x9270: ['COMPRESSED_R11_EAC', 0.5],
    0x9272: ['COMPRESSED_RG11_EAC', 1],
    0x93B0: ['COMPRESSED_RGBA_ASTC_4x4', 1],
    0x93D0: ['COMPRESSED_SRGB8_ALPHA8_ASTC_4x4', 1],
  }

  const TARGET_NAME = {
    0x0DE1: '2D',
    0x8513: 'CUBE_MAP',
    0x8C1A: '2D_ARRAY',
    0x806F: '3D',
    0x8892: 'ARRAY_BUFFER',
    0x8893: 'ELEMENT_ARRAY_BUFFER',
    0x8A11: 'UNIFORM_BUFFER',
    0x8C8E: 'TRANSFORM_FEEDBACK',
    0x8F36: 'COPY_READ',
    0x8F37: 'COPY_WRITE',
    0x88EB: 'PIXEL_PACK',
    0x88EC: 'PIXEL_UNPACK',
  }

  const ATTACH_NAME = (a) => {
    if (a === 0x8D00) return 'DEPTH'
    if (a === 0x8D20) return 'STENCIL'
    if (a === 0x821A) return 'DEPTH_STENCIL'
    if (a >= 0x8CE0 && a <= 0x8CEF) return `COLOR${a - 0x8CE0}`
    return `0x${a.toString(16)}`
  }

  function bppOf(internalFormat, type) {
    const row = FMT[internalFormat]
    if (row) {
      // Unsized formats depend on `type`
      if (internalFormat === 0x1908 || internalFormat === 0x1907 || internalFormat === 0x1906 || internalFormat === 0x1909 || internalFormat === 0x190A) {
        const ch = row[1]
        if (type === 0x1406) return [row[0] + '_F32', ch * 4] // FLOAT
        if (type === 0x140B || type === 0x8D61) return [row[0] + '_F16', ch * 2] // HALF_FLOAT
        if (type === 0x8363 || type === 0x8033 || type === 0x8034) return [row[0] + '_16', 2]
      }
      return row
    }
    return [`0x${(internalFormat >>> 0).toString(16)}`, 4]
  }

  function levelBytes(w, h, d, bpp, compressed) {
    if (compressed) {
      const bw = Math.max(1, Math.ceil(w / 4))
      const bh = Math.max(1, Math.ceil(h / 4))
      return bw * bh * 16 * bpp * d
    }
    return Math.max(1, w) * Math.max(1, h) * Math.max(1, d) * bpp
  }

  function recomputeTexBytes(rec) {
    let total = 0
    for (const b of rec.levels.values()) total += b
    rec.bytes = total
  }

  // Per-context state
  const ctxState = new WeakMap()
  const stateOf = (gl) => {
    let s = ctxState.get(gl)
    if (!s) {
      s = {
        activeUnit: 0,
        boundTex: new Map(), // `${unit}:${target}` -> WebGLTexture
        boundBuf: new Map(), // target -> WebGLBuffer
        boundRb: null,
        boundFbo: new Map(), // target -> WebGLFramebuffer
      }
      ctxState.set(gl, s)
      mem.gl.contexts++
    }
    return s
  }

  const bindKeyForTexTarget = (target) => (target >= 0x8515 && target <= 0x851A ? 0x8513 : target)

  const P = WebGL2RenderingContext.prototype
  const orig = {}
  for (const k of [
    'activeTexture', 'createTexture', 'deleteTexture', 'bindTexture',
    'texImage2D', 'texImage3D', 'texStorage2D', 'texStorage3D',
    'compressedTexImage2D', 'compressedTexImage3D', 'generateMipmap',
    'createRenderbuffer', 'deleteRenderbuffer', 'bindRenderbuffer',
    'renderbufferStorage', 'renderbufferStorageMultisample',
    'createBuffer', 'deleteBuffer', 'bindBuffer', 'bufferData',
    'createFramebuffer', 'deleteFramebuffer', 'bindFramebuffer',
    'framebufferTexture2D', 'framebufferTextureLayer', 'framebufferRenderbuffer',
    'createProgram', 'deleteProgram', 'useProgram', 'createShader', 'deleteShader',
    'drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced',
  ]) orig[k] = P[k]

  P.activeTexture = function (unit) {
    stateOf(this).activeUnit = unit - 0x84C0
    return orig.activeTexture.call(this, unit)
  }
  P.createTexture = function () {
    const tex = orig.createTexture.call(this)
    if (tex) {
      mem.gl.texCreated++
      mem.gl.textures.set(tex, {
        id: mem.gl.nextId++,
        target: 0,
        format: 0,
        formatName: '?',
        bpp: 4,
        compressed: false,
        width: 0,
        height: 0,
        depth: 1,
        levels: new Map(),
        mipmapped: false,
        hasData: false,
        bytes: 0,
        createdAt: sec(),
        phase: mem.phase,
        note: mem.recentNote,
        fboAttachments: new Set(),
      })
    }
    return tex
  }
  P.deleteTexture = function (tex) {
    if (tex && mem.gl.textures.delete(tex)) mem.gl.texDeleted++
    return orig.deleteTexture.call(this, tex)
  }
  P.bindTexture = function (target, tex) {
    const s = stateOf(this)
    s.boundTex.set(`${s.activeUnit}:${target}`, tex)
    return orig.bindTexture.call(this, target, tex)
  }

  function recordTex2D(gl, target, level, internalFormat, width, height, type, hasData, compressed, byteOverride) {
    const s = stateOf(gl)
    const bindTarget = bindKeyForTexTarget(target)
    const tex = s.boundTex.get(`${s.activeUnit}:${bindTarget}`)
    const rec = tex && mem.gl.textures.get(tex)
    if (!rec) return
    const [fname, bpp] = bppOf(internalFormat, type)
    rec.target = bindTarget
    rec.format = internalFormat
    rec.formatName = fname
    rec.bpp = bpp
    rec.compressed = compressed
    if (level === 0) {
      rec.width = width
      rec.height = height
      rec.depth = bindTarget === 0x8513 ? 6 : 1
      rec.hasData = rec.hasData || hasData
      // Re-allocating level 0 may reset previous dimensions; keep per-face keys for cubemaps
      if (bindTarget !== 0x8513 && rec.levels.size > 1 && !rec.mipmapped) rec.levels.clear()
    }
    const faceKey = bindTarget === 0x8513 ? `${target}:${level}` : `0:${level}`
    const bytes = byteOverride != null ? byteOverride : levelBytes(width, height, 1, bpp, compressed)
    rec.levels.set(faceKey, bytes)
    recomputeTexBytes(rec)
  }

  P.texImage2D = function (...a) {
    const ret = orig.texImage2D.apply(this, a)
    if (a.length >= 9) {
      const [target, level, internalFormat, width, height, , , type, src] = a
      recordTex2D(this, target, level, internalFormat, width, height, type, src != null, false, null)
    } else if (a.length === 6) {
      const [target, level, internalFormat, , type, src] = a
      const w = src?.width ?? src?.videoWidth ?? 0
      const h = src?.height ?? src?.videoHeight ?? 0
      recordTex2D(this, target, level, internalFormat, w, h, type, src != null, false, null)
    }
    return ret
  }

  P.texImage3D = function (...a) {
    const ret = orig.texImage3D.apply(this, a)
    const [target, level, internalFormat, width, height, depth, , , type, src] = a
    const s = stateOf(this)
    const tex = s.boundTex.get(`${s.activeUnit}:${target}`)
    const rec = tex && mem.gl.textures.get(tex)
    if (rec) {
      const [fname, bpp] = bppOf(internalFormat, type)
      rec.target = target
      rec.format = internalFormat
      rec.formatName = fname
      rec.bpp = bpp
      rec.compressed = false
      if (level === 0) { rec.width = width; rec.height = height; rec.depth = depth; rec.hasData = rec.hasData || src != null }
      rec.levels.set(`0:${level}`, levelBytes(width, height, depth, bpp, false))
      recomputeTexBytes(rec)
    }
    return ret
  }

  P.texStorage2D = function (target, levels, internalFormat, width, height) {
    const ret = orig.texStorage2D.call(this, target, levels, internalFormat, width, height)
    const s = stateOf(this)
    const tex = s.boundTex.get(`${s.activeUnit}:${target}`)
    const rec = tex && mem.gl.textures.get(tex)
    if (rec) {
      const [fname, bpp] = bppOf(internalFormat, 0)
      const isComp = fname.startsWith('COMPRESSED_')
      const faces = target === 0x8513 ? 6 : 1
      rec.target = target
      rec.format = internalFormat
      rec.formatName = fname
      rec.bpp = bpp
      rec.compressed = isComp
      rec.width = width
      rec.height = height
      rec.depth = faces
      rec.mipmapped = levels > 1
      rec.immutable = true
      rec.levels.clear()
      for (let l = 0; l < levels; l++) {
        const lw = Math.max(1, width >> l)
        const lh = Math.max(1, height >> l)
        rec.levels.set(`0:${l}`, levelBytes(lw, lh, faces, bpp, isComp))
      }
      recomputeTexBytes(rec)
    }
    return ret
  }

  P.texStorage3D = function (target, levels, internalFormat, width, height, depth) {
    const ret = orig.texStorage3D.call(this, target, levels, internalFormat, width, height, depth)
    const s = stateOf(this)
    const tex = s.boundTex.get(`${s.activeUnit}:${target}`)
    const rec = tex && mem.gl.textures.get(tex)
    if (rec) {
      const [fname, bpp] = bppOf(internalFormat, 0)
      const isComp = fname.startsWith('COMPRESSED_')
      rec.target = target
      rec.format = internalFormat
      rec.formatName = fname
      rec.bpp = bpp
      rec.compressed = isComp
      rec.width = width
      rec.height = height
      rec.depth = depth
      rec.mipmapped = levels > 1
      rec.immutable = true
      rec.levels.clear()
      const isArray = target === 0x8C1A
      for (let l = 0; l < levels; l++) {
        const lw = Math.max(1, width >> l)
        const lh = Math.max(1, height >> l)
        const ld = isArray ? depth : Math.max(1, depth >> l)
        rec.levels.set(`0:${l}`, levelBytes(lw, lh, ld, bpp, isComp))
      }
      recomputeTexBytes(rec)
    }
    return ret
  }

  P.compressedTexImage2D = function (...a) {
    const ret = orig.compressedTexImage2D.apply(this, a)
    const [target, level, internalFormat, width, height, , dataOrSize, srcOffset, srcLengthOverride] = a
    const [, bpp] = bppOf(internalFormat, 0)
    const byteLen = typeof dataOrSize === 'number'
      ? dataOrSize
      : (srcLengthOverride != null && srcLengthOverride > 0)
        ? srcLengthOverride * (dataOrSize?.BYTES_PER_ELEMENT || 1)
        : (srcOffset != null && srcOffset > 0)
          ? levelBytes(width, height, 1, bpp, true)
          : (dataOrSize?.byteLength ?? levelBytes(width, height, 1, bpp, true))
    recordTex2D(this, target, level, internalFormat, width, height, 0, true, true, byteLen)
    return ret
  }

  P.compressedTexImage3D = function (...a) {
    const ret = orig.compressedTexImage3D.apply(this, a)
    const [target, level, internalFormat, width, height, depth, , dataOrSize, srcOffset, srcLengthOverride] = a
    const s = stateOf(this)
    const tex = s.boundTex.get(`${s.activeUnit}:${target}`)
    const rec = tex && mem.gl.textures.get(tex)
    if (rec) {
      const [fname, bpp] = bppOf(internalFormat, 0)
      rec.target = target
      rec.format = internalFormat
      rec.formatName = fname
      rec.bpp = bpp
      rec.compressed = true
      if (level === 0) { rec.width = width; rec.height = height; rec.depth = depth; rec.hasData = true }
      const byteLen = typeof dataOrSize === 'number'
        ? dataOrSize
        : (srcLengthOverride != null && srcLengthOverride > 0)
          ? srcLengthOverride * (dataOrSize?.BYTES_PER_ELEMENT || 1)
          : (srcOffset != null && srcOffset > 0)
            ? levelBytes(width, height, depth, bpp, true)
            : (dataOrSize?.byteLength ?? levelBytes(width, height, depth, bpp, true))
      rec.levels.set(`0:${level}`, byteLen)
      recomputeTexBytes(rec)
    }
    return ret
  }

  P.generateMipmap = function (target) {
    const ret = orig.generateMipmap.call(this, target)
    const s = stateOf(this)
    const tex = s.boundTex.get(`${s.activeUnit}:${target}`)
    const rec = tex && mem.gl.textures.get(tex)
    if (rec && rec.width > 0 && rec.height > 0 && !rec.immutable) {
      rec.mipmapped = true
      const maxDim = Math.max(rec.width, rec.height, target === 0x806F ? rec.depth : 1)
      const numLevels = Math.floor(Math.log2(maxDim)) + 1
      const isArray = target === 0x8C1A
      const isCube = target === 0x8513
      for (let l = 1; l < numLevels; l++) {
        const lw = Math.max(1, rec.width >> l)
        const lh = Math.max(1, rec.height >> l)
        const ld = isArray ? rec.depth : isCube ? 1 : Math.max(1, rec.depth >> l)
        if (isCube) {
          for (let f = 0x8515; f <= 0x851A; f++) {
            rec.levels.set(`${f}:${l}`, levelBytes(lw, lh, 1, rec.bpp, rec.compressed))
          }
        } else {
          rec.levels.set(`0:${l}`, levelBytes(lw, lh, ld, rec.bpp, rec.compressed))
        }
      }
      recomputeTexBytes(rec)
    }
    return ret
  }

  // Renderbuffers
  P.createRenderbuffer = function () {
    const rb = orig.createRenderbuffer.call(this)
    if (rb) {
      mem.gl.rbCreated++
      mem.gl.renderbuffers.set(rb, {
        id: mem.gl.nextId++,
        format: 0,
        formatName: '?',
        width: 0,
        height: 0,
        samples: 1,
        bytes: 0,
        createdAt: sec(),
        phase: mem.phase,
        note: mem.recentNote,
        fboAttachments: new Set(),
      })
    }
    return rb
  }
  P.deleteRenderbuffer = function (rb) {
    if (rb && mem.gl.renderbuffers.delete(rb)) mem.gl.rbDeleted++
    return orig.deleteRenderbuffer.call(this, rb)
  }
  P.bindRenderbuffer = function (target, rb) {
    stateOf(this).boundRb = rb
    return orig.bindRenderbuffer.call(this, target, rb)
  }
  P.renderbufferStorage = function (target, internalFormat, width, height) {
    const ret = orig.renderbufferStorage.call(this, target, internalFormat, width, height)
    const rb = stateOf(this).boundRb
    const rec = rb && mem.gl.renderbuffers.get(rb)
    if (rec) {
      const [fname, bpp] = bppOf(internalFormat, 0)
      rec.format = internalFormat; rec.formatName = fname; rec.width = width; rec.height = height; rec.samples = 1
      rec.bytes = width * height * bpp
    }
    return ret
  }
  P.renderbufferStorageMultisample = function (target, samples, internalFormat, width, height) {
    const ret = orig.renderbufferStorageMultisample.call(this, target, samples, internalFormat, width, height)
    const rb = stateOf(this).boundRb
    const rec = rb && mem.gl.renderbuffers.get(rb)
    if (rec) {
      const [fname, bpp] = bppOf(internalFormat, 0)
      const eff = Math.max(1, samples)
      rec.format = internalFormat; rec.formatName = fname; rec.width = width; rec.height = height; rec.samples = eff
      rec.bytes = width * height * bpp * eff
    }
    return ret
  }

  // Buffers
  P.createBuffer = function () {
    const b = orig.createBuffer.call(this)
    if (b) {
      mem.gl.bufCreated++
      mem.gl.buffers.set(b, {
        id: mem.gl.nextId++,
        target: 0,
        targetName: '?',
        bytes: 0,
        usage: 0,
        createdAt: sec(),
        phase: mem.phase,
        note: mem.recentNote,
      })
    }
    return b
  }
  P.deleteBuffer = function (b) {
    if (b && mem.gl.buffers.delete(b)) mem.gl.bufDeleted++
    return orig.deleteBuffer.call(this, b)
  }
  P.bindBuffer = function (target, b) {
    stateOf(this).boundBuf.set(target, b)
    return orig.bindBuffer.call(this, target, b)
  }
  P.bufferData = function (target, srcOrSize, usage, srcOffset, length) {
    const ret = orig.bufferData.apply(this, arguments)
    const b = stateOf(this).boundBuf.get(target)
    const rec = b && mem.gl.buffers.get(b)
    if (rec) {
      rec.target = target
      rec.targetName = TARGET_NAME[target] ?? `0x${target.toString(16)}`
      rec.usage = usage
      if (typeof srcOrSize === 'number') rec.bytes = srcOrSize
      else if (length != null && srcOrSize) rec.bytes = length * (srcOrSize.BYTES_PER_ELEMENT || 1)
      else rec.bytes = srcOrSize?.byteLength ?? 0
    }
    return ret
  }

  // Framebuffer attachments -> helps identify owners of render targets / shadows / mirrors / viewports
  P.bindFramebuffer = function (target, fbo) {
    const s = stateOf(this)
    if (target === 0x8D40) { s.boundFbo.set(0x8CA8, fbo); s.boundFbo.set(0x8CA9, fbo) }
    else s.boundFbo.set(target, fbo)
    return orig.bindFramebuffer.call(this, target, fbo)
  }
  P.framebufferTexture2D = function (target, attachment, textarget, tex, level) {
    const rec = tex && mem.gl.textures.get(tex)
    if (rec) rec.fboAttachments.add(ATTACH_NAME(attachment))
    return orig.framebufferTexture2D.call(this, target, attachment, textarget, tex, level)
  }
  P.framebufferTextureLayer = function (target, attachment, tex, level, layer) {
    const rec = tex && mem.gl.textures.get(tex)
    if (rec) rec.fboAttachments.add(ATTACH_NAME(attachment) + '[layer]')
    return orig.framebufferTextureLayer.call(this, target, attachment, tex, level, layer)
  }
  P.framebufferRenderbuffer = function (target, attachment, rbTarget, rb) {
    const rec = rb && mem.gl.renderbuffers.get(rb)
    if (rec) rec.fboAttachments.add(ATTACH_NAME(attachment))
    return orig.framebufferRenderbuffer.call(this, target, attachment, rbTarget, rb)
  }

  // Programs & Shaders
  P.createProgram = function () { const p = orig.createProgram.call(this); if (p) mem.gl.programs.add(p); return p }
  P.deleteProgram = function (p) { mem.gl.programs.delete(p); return orig.deleteProgram.call(this, p) }
  P.useProgram = function (p) { stateOf(this).boundProg = p; if (p) mem.gl.usedPrograms.add(p); return orig.useProgram.call(this, p) }
  for (const dn of ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced']) {
    P[dn] = function (...a) { const p = stateOf(this).boundProg; if (p) mem.gl.drawnPrograms.add(p); return orig[dn].apply(this, a) }
  }
  P.createShader = function (t) { const s = orig.createShader.call(this, t); if (s) mem.gl.shaders.add(s); return s }
  P.deleteShader = function (s) { mem.gl.shaders.delete(s); return orig.deleteShader.call(this, s) }

  // Hook Engine.prototype.copyToFS once index.js loads, and atumCourier.take to tag phases/owners
  const origDefine = Object.defineProperty
  let hookedCourier = false
  const checkHooks = () => {
    if (!hookedCourier && window.atumCourier && !window.atumCourier.__memHooked) {
      hookedCourier = true
      window.atumCourier.__memHooked = true
      const origAsk = window.atumCourier.ask
      const origTake = window.atumCourier.take
      const urls = new Map()
      window.atumCourier.ask = function (id, addr) {
        urls.set(id, String(addr).split('/').pop())
        return origAsk.call(this, id, addr)
      }
      window.atumCourier.take = function (id) {
        const name = urls.get(id)
        urls.delete(id)
        if (name) {
          mem.recentNote = `courier:${name}`
          if (name.includes('people')) mem.phase = 'people'
        }
        return origTake.call(this, id)
      }
    }
    if (window.Engine && !window.Engine.__memHooked) {
      window.Engine.__memHooked = true
      const origStart = window.Engine.prototype.start
      window.Engine.prototype.start = function (...args) {
        mem.phase = 'engine_start'
        mem.recentNote = 'engine_start'
        return origStart.apply(this, args)
      }
      const origCopy = window.Engine.prototype.copyToFS
      window.Engine.prototype.copyToFS = function (path, buf) {
        mem.copyToFS.push({ t: sec(), path, bytes: buf?.byteLength ?? 0 })
        return origCopy.call(this, path, buf)
      }
    }
  }
  setInterval(checkHooks, 50)

  // Infer human-readable owner hint for a texture/renderbuffer
  function texOwner(rec, canvasW, canvasH) {
    const att = [...rec.fboAttachments].join(',')
    const w = rec.width, h = rec.height
    if (att) {
      if (rec.formatName.startsWith('DEPTH') && w === h && w >= 1024) return `shadow_atlas (${att})`
      if (w === canvasW && h === canvasH) return `main_screen_fb (${att})`
      if (Math.abs(w - canvasW / 2) <= 2 && Math.abs(h - canvasH / 2) <= 2) return `3d_viewport_halfres (${att})`
      if (w === 768 && h === 470) return `dashboard_viewport (${att})`
      if (w <= 360 && h <= 360 && w >= 120) return `mirror_or_probe_fb (${att})`
      if (rec.target === 0x8513) return `cubemap_fb (${att})`
      return `render_target (${att})`
    }
    if (rec.target === 0x8513) return `sky_or_reflection_cubemap (${rec.phase})`
    if (rec.target === 0x8C1A) return `texture_2d_array/stack (${rec.phase}, ${rec.note})`
    if (rec.formatName === 'RGBA32F' && h <= 64) return `multimesh_or_skin_buffer_tex (${rec.phase})`
    return `asset_tex (${rec.phase}, ${rec.note})`
  }

  // Snapshot helper called from Node
  mem.snapshot = (includeTop = false) => {
    const c = document.getElementById('canvas')
    const cw = c?.width ?? 0, ch = c?.height ?? 0

    // WASM memory: total bytes + non-zero 4KB pages
    let wasmTotalBytes = 0
    let wasmNonZeroBytes = 0
    for (const entry of mem.wasmMemories) {
      const buf = entry.mem.buffer
      wasmTotalBytes += buf.byteLength
      const u32 = new Uint32Array(buf)
      const stride = 1024 // 4096 bytes = 1024 uint32s
      let nonZeroPages = 0
      for (let off = 0; off < u32.length; off += stride) {
        const end = Math.min(off + stride, u32.length)
        for (let i = off; i < end; i++) {
          if (u32[i] !== 0) { nonZeroPages++; break }
        }
      }
      wasmNonZeroBytes += nonZeroPages * 4096
    }

    // GL totals
    let texBytes = 0, rbBytes = 0, bufBytes = 0
    const texByFormat = {}, texByTarget = {}, bufByTarget = {}
    const allTexAndRb = []
    const texGroups = new Map()
    const cubeMaps = []
    for (const rec of mem.gl.textures.values()) {
      texBytes += rec.bytes
      texByFormat[rec.formatName] = (texByFormat[rec.formatName] ?? 0) + rec.bytes
      const tn = TARGET_NAME[rec.target] ?? `0x${rec.target.toString(16)}`
      texByTarget[tn] = (texByTarget[tn] ?? 0) + rec.bytes
      if (includeTop && rec.bytes > 0) {
        const dims = rec.depth > 1 ? `${rec.width}x${rec.height}x${rec.depth}` : `${rec.width}x${rec.height}`
        const owner = texOwner(rec, cw, ch)
        const gkey = `${tn} ${dims} ${rec.formatName}${rec.fboAttachments.size ? ' [' + [...rec.fboAttachments].join(',') + ']' : ''}`
        const g = texGroups.get(gkey) ?? { key: gkey, count: 0, bytes: 0, sampleOwner: owner }
        g.count++
        g.bytes += rec.bytes
        texGroups.set(gkey, g)
        if (tn === 'CUBE_MAP') {
          cubeMaps.push({ id: rec.id, mb: +(rec.bytes / 1048576).toFixed(2), dims, format: rec.formatName, mips: rec.levels.size, immutable: !!rec.immutable, att: [...rec.fboAttachments].join(','), at: rec.createdAt, phase: rec.phase })
        }
        allTexAndRb.push({
          kind: 'TEX',
          id: rec.id,
          mb: +(rec.bytes / 1048576).toFixed(2),
          bytes: rec.bytes,
          dims,
          format: rec.formatName,
          target: tn,
          mips: rec.levels.size,
          owner,
          at: rec.createdAt,
        })
      }
    }
    for (const rec of mem.gl.renderbuffers.values()) {
      rbBytes += rec.bytes
      const key = `RB:${rec.formatName}${rec.samples > 1 ? `(${rec.samples}x)` : ''}`
      texByFormat[key] = (texByFormat[key] ?? 0) + rec.bytes
      if (includeTop && rec.bytes > 0) {
        const dims = `${rec.width}x${rec.height}@${rec.samples}x`
        const owner = texOwner(rec, cw, ch)
        const gkey = `RB ${dims} ${rec.formatName}${rec.fboAttachments.size ? ' [' + [...rec.fboAttachments].join(',') + ']' : ''}`
        const g = texGroups.get(gkey) ?? { key: gkey, count: 0, bytes: 0, sampleOwner: owner }
        g.count++
        g.bytes += rec.bytes
        texGroups.set(gkey, g)
        allTexAndRb.push({
          kind: 'RB',
          id: rec.id,
          mb: +(rec.bytes / 1048576).toFixed(2),
          bytes: rec.bytes,
          dims,
          format: rec.formatName,
          target: 'RENDERBUFFER',
          mips: 1,
          owner,
          at: rec.createdAt,
        })
      }
    }
    const allBufs = []
    const bufGroups = new Map()
    for (const rec of mem.gl.buffers.values()) {
      bufBytes += rec.bytes
      bufByTarget[rec.targetName] = (bufByTarget[rec.targetName] ?? 0) + rec.bytes
      if (includeTop && rec.bytes > 0) {
        const usage = rec.usage === 0x88E4 ? 'STATIC' : rec.usage === 0x88E8 ? 'DYNAMIC' : rec.usage === 0x88E0 ? 'STREAM' : `0x${rec.usage.toString(16)}`
        const bucket = rec.bytes === 2097152 ? '2MB_exact' : rec.bytes >= 1048576 ? '>=1MB' : rec.bytes >= 131072 ? '128K-1M' : rec.bytes >= 16384 ? '16K-128K' : '<16K'
        const gkey = `${rec.targetName} ${usage} ${bucket}`
        const g = bufGroups.get(gkey) ?? { key: gkey, count: 0, bytes: 0 }
        g.count++
        g.bytes += rec.bytes
        bufGroups.set(gkey, g)
        allBufs.push({
          id: rec.id,
          mb: +(rec.bytes / 1048576).toFixed(2),
          bytes: rec.bytes,
          target: rec.targetName,
          usage,
          phase: rec.phase,
          note: rec.note,
          at: rec.createdAt,
        })
      }
    }
    allTexAndRb.sort((a, b) => b.bytes - a.bytes)
    allBufs.sort((a, b) => b.bytes - a.bytes)
    const topTexGroups = [...texGroups.values()].sort((a, b) => b.bytes - a.bytes).slice(0, 25).map((g) => ({ ...g, mb: +(g.bytes / 1048576).toFixed(2) }))
    const topBufGroups = [...bufGroups.values()].sort((a, b) => b.bytes - a.bytes).slice(0, 20).map((g) => ({ ...g, mb: +(g.bytes / 1048576).toFixed(2) }))

    const audioBytes = mem.decodedAudio.reduce((a, x) => a + x.bytes, 0)
    const copyBytes = mem.copyToFS.reduce((a, x) => a + x.bytes, 0)
    const f = mem.frames.splice(0).sort((a, b) => a - b)
    const frameStats = f.length
      ? {
          n: f.length,
          midMs: +f[f.length >> 1].toFixed(1),
          p95Ms: +f[Math.floor(f.length * 0.95)].toFixed(1),
          maxMs: +f.at(-1).toFixed(1),
          over50: f.filter((x) => x > 50).length,
          over100: f.filter((x) => x > 100).length,
        }
      : null

    const roundMap = (m) => Object.fromEntries(Object.entries(m).sort((a, b) => b[1] - a[1]).map(([k, v]) => [k, +(v / 1048576).toFixed(2)]))

    return {
      t: sec(),
      canvas: `${cw}x${ch}`,
      curtain: window.curtain ?? null,
      waitGone: !document.getElementById('wait'),
      wasm: {
        totalMB: +(wasmTotalBytes / 1048576).toFixed(1),
        nonZeroMB: +(wasmNonZeroBytes / 1048576).toFixed(1),
        growCount: mem.wasmGrows.length,
      },
      js: {
        usedMB: +((performance.memory?.usedJSHeapSize ?? 0) / 1048576).toFixed(1),
        totalMB: +((performance.memory?.totalJSHeapSize ?? 0) / 1048576).toFixed(1),
        copyToFSMB: +(copyBytes / 1048576).toFixed(1),
        audioDecodedMB: +(audioBytes / 1048576).toFixed(1),
      },
      gl: {
        totalMB: +((texBytes + rbBytes + bufBytes) / 1048576).toFixed(1),
        texMB: +(texBytes / 1048576).toFixed(1),
        texCount: mem.gl.textures.size,
        rbMB: +(rbBytes / 1048576).toFixed(1),
        rbCount: mem.gl.renderbuffers.size,
        bufMB: +(bufBytes / 1048576).toFixed(1),
        bufCount: mem.gl.buffers.size,
        programs: mem.gl.programs.size,
        usedPrograms: mem.gl.usedPrograms.size,
        drawnPrograms: mem.gl.drawnPrograms.size,
        shaders: mem.gl.shaders.size,
        texByFormatMB: roundMap(texByFormat),
        texByTargetMB: roundMap(texByTarget),
        bufByTargetMB: roundMap(bufByTarget),
      },
      ahead: window.atumAhead ? { all: atumAhead.all, done: atumAhead.done, taken: atumAhead.taken, missed: atumAhead.missed, hurried: atumAhead.hurried, waited: atumAhead.waited } : null,
      frames: frameStats,
      ...(includeTop
        ? {
            top20TexturesAndRBs: allTexAndRb.slice(0, 20),
            top20Buffers: allBufs.slice(0, 20),
            topTexGroups,
            topBufGroups,
            cubeMaps,
            wasmGrows: mem.wasmGrows,
            longFrames: mem.longFrames,
            copyToFS: mem.copyToFS,
            decodedAudioCount: mem.decodedAudio.length,
            fetchCount: mem.fetchSizes.length,
          }
        : {}),
    }
  }
}

const size = { viewport: { width: wide, height: high }, deviceScaleFactor: dense }
const context = await chromium.launchPersistentContext(kept, {
  ...size,
  channel: 'chrome',
  headless: true,
  args: ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--enable-precise-memory-info', '--mute-audio'],
})
const page = context.pages()[0] ?? await context.newPage()
const cdp = await context.newCDPSession(page)
await cdp.send('Performance.enable')

const consoleState = []
const errors = []
let netBytes = 0
page.on('console', (m) => {
  const txt = m.text()
  if (txt.startsWith('STATE ') || txt.startsWith('Prepared ') || txt.startsWith('Window ')) consoleState.push(txt.slice(0, 220))
  if (/^ERROR:/.test(txt) && !txt.includes('Node origin and target are in the same position')) errors.push(txt.slice(0, 220))
})
page.on('pageerror', (e) => errors.push('PAGE ERROR: ' + String(e).slice(0, 220)))
page.on('crash', () => errors.push('CRASHED'))
page.on('response', (r) => {
  netBytes += Number(r.headers()['content-length'] ?? 0) * (r.status() === 200)
})

await page.addInitScript(() => {
  indexedDB.deleteDatabase('/userfs')
  indexedDB.deleteDatabase('/home/web_user')
})
await page.addInitScript(INIT_SCRIPT)

const t0 = Date.now()
const soon = (p, ms = 20000) => Promise.race([p, new Promise((k) => setTimeout(k, ms, null))]).catch(() => null)
const moments = []

async function sample(label, includeTop = false) {
  // Run GC via CDP if supported so JS heap numbers reflect live objects cleanly? No, measure real live state first, also record CDP metrics.
  const snap = await soon(page.evaluate((top) => window.__mem.snapshot(top), includeTop), 25000)
  const perf = await soon(cdp.send('Performance.getMetrics'), 5000)
  const os = measureOsProcesses(kept)
  const cdpJsUsed = perf?.metrics?.find((m) => m.name === 'JSHeapUsedSize')?.value ?? null
  const cdpJsTotal = perf?.metrics?.find((m) => m.name === 'JSHeapTotalSize')?.value ?? null
  const row = {
    label,
    wallSec: +((Date.now() - t0) / 1000).toFixed(1),
    netMB: +(netBytes / 1e6).toFixed(1),
    snap,
    cdpJsMB: cdpJsUsed != null ? { used: +(cdpJsUsed / 1048576).toFixed(1), total: +(cdpJsTotal / 1048576).toFixed(1) } : null,
    os,
    lastState: consoleState.at(-1) ?? null,
  }
  moments.push(row)
  const w = snap?.wasm ?? {}, j = snap?.js ?? {}, g = snap?.gl ?? {}
  console.log(
    `[${label} @ ${row.wallSec}s] ` +
    `OS: tab ${os.renderer?.footprintMB ?? '?'} MB + GPU ${os.gpu?.footprintMB ?? '?'} MB = ${os.tabPlusGpuMB} MB | ` +
    `WASM: ${w.totalMB}/${w.nonZeroMB} MB (alloc/used) | ` +
    `JS: ${j.usedMB}/${j.totalMB} MB | ` +
    `GL: ${g.totalMB} MB (tex ${g.texMB} [${g.texCount}], rb ${g.rbMB} [${g.rbCount}], buf ${g.bufMB} [${g.bufCount}], prog ${g.programs}/${g.usedPrograms}/${g.drawnPrograms})` +
    (snap?.frames ? ` | frames: mid ${snap.frames.midMs}ms p95 ${snap.frames.p95Ms}ms max ${snap.frames.maxMs}ms` : '')
  )
  return row
}

await page.goto(url, { waitUntil: 'commit' })

// 1. Wait for #wait to disappear (engine initialized, game ready)
await page.waitForFunction(() => !document.getElementById('wait'), null, { timeout: limitMs }).catch(() => {})
await page.evaluate(() => { window.__mem.phase = 'curtain' })
await sample('game_ready')

// 2. Wait for curtain to open
await page.waitForFunction(() => window.curtain === 'open', null, { timeout: limitMs }).catch(() => {})
await page.evaluate(() => { window.__mem.phase = 'open' })
await sample('curtain_open')

// Press driving keys (default 'g' = auto-drive)
if (KEYS) {
  await page.mouse.click(wide / 2, high / 4)
  for (const key of KEYS) {
    await page.keyboard.press(key, { delay: 120 })
    await new Promise((k) => setTimeout(k, 350))
  }
}

// 3. Drive and sample at +10s and +secs
const tOpen = Date.now()
const waitUntil = async (targetMs) => {
  const rem = targetMs - (Date.now() - tOpen)
  if (rem > 0) await new Promise((k) => setTimeout(k, rem))
}

if (secs >= 15) {
  await waitUntil(10000)
  await sample('drive_10s')
}
await waitUntil(secs * 1000)
const finalRow = await sample(`drive_${secs}s`, true)

// Also report true retained footprint after a V8 GC cycle (separate from the live pre-GC reading above).
await soon(cdp.send('HeapProfiler.enable'), 5000)
await soon(cdp.send('HeapProfiler.collectGarbage'), 10000)
await new Promise((k) => setTimeout(k, 800))
await sample(`drive_${secs}s_gc`, false)

// Print detailed breakdown from final snapshot
const s = finalRow.snap
if (s) {
  console.log('\n=== WebGL by format (MB) ===')
  for (const [k, v] of Object.entries(s.gl.texByFormatMB)) if (v >= 0.1) console.log(`  ${k.padEnd(36)} ${String(v).padStart(7)} MB`)
  console.log('\n=== WebGL textures by target (MB) ===')
  for (const [k, v] of Object.entries(s.gl.texByTargetMB)) if (v >= 0.1) console.log(`  ${k.padEnd(24)} ${String(v).padStart(7)} MB`)
  console.log('\n=== WebGL buffers by target (MB) ===')
  for (const [k, v] of Object.entries(s.gl.bufByTargetMB)) if (v >= 0.1) console.log(`  ${k.padEnd(24)} ${String(v).padStart(7)} MB`)

  console.log('\n=== Top 25 texture/RB groups by (target, dims, format) ===')
  for (const g of s.topTexGroups ?? []) {
    console.log(`  ${String(g.mb).padStart(7)} MB  (${String(g.count).padStart(3)}x)  ${g.key.padEnd(46)} ${g.sampleOwner}`)
  }

  console.log('\n=== Buffer groups by (target, usage, size) ===')
  for (const g of s.topBufGroups ?? []) {
    console.log(`  ${String(g.mb).padStart(7)} MB  (${String(g.count).padStart(5)}x)  ${g.key}`)
  }

  if (s.cubeMaps?.length) {
    console.log(`\n=== CUBE_MAP textures (${s.cubeMaps.length}) ===`)
    for (const c of s.cubeMaps.slice(0, 15)) {
      console.log(`  ${String(c.mb).padStart(6)} MB  ${c.dims.padEnd(14)} ${c.format.padEnd(14)} mips=${c.mips} imm=${c.immutable} att=[${c.att}] @${c.at}s ${c.phase}`)
    }
  }

  console.log('\n=== Top 20 largest alive GL textures & renderbuffers ===')
  for (const [i, x] of s.top20TexturesAndRBs.entries()) {
    console.log(`  ${String(i + 1).padStart(2)}. ${String(x.mb).padStart(6)} MB  ${x.kind.padEnd(3)} ${x.dims.padEnd(16)} ${x.format.padEnd(22)} mips=${String(x.mips).padEnd(2)} ${x.target.padEnd(12)} ${x.owner}`)
  }

  console.log('\n=== Top 20 largest alive GL buffers ===')
  for (const [i, x] of s.top20Buffers.entries()) {
    console.log(`  ${String(i + 1).padStart(2)}. ${String(x.mb).padStart(6)} MB  ${x.target.padEnd(20)} ${x.usage.padEnd(8)} @${String(x.at).padStart(5)}s  ${x.phase} (${x.note})`)
  }

  console.log('\n=== WASM linear memory growth timeline ===')
  for (const g of s.wasmGrows) {
    console.log(`  @${String(g.t).padStart(5)}s  ${String(g.beforeMB).padStart(6)} -> ${String(g.afterMB).padStart(6)} MB (+${g.deltaMB} MB)  [${g.phase}] ${g.note}`)
  }

  console.log('\n=== macOS footprint top categories (final) ===')
  for (const [name, proc] of [['Renderer', finalRow.os.renderer], ['GPU', finalRow.os.gpu]]) {
    if (!proc) continue
    console.log(`  ${name} (pid ${proc.pid}, footprint ${proc.footprintMB} MB, RSS ${proc.rssMB} MB):`)
    for (const c of (proc.topCategories ?? []).slice(0, 10)) {
      console.log(`    ${String(c.dirtyMB).padStart(7)} MB dirty  (${String(c.reclaimableMB).padStart(6)} MB recl, ${String(c.regions).padStart(4)} reg)  ${c.category}`)
    }
  }

  console.log('\n=== Long frames (>100ms) ===', JSON.stringify(s.longFrames))
  console.log('=== Shaders ===', JSON.stringify(s.ahead))
  console.log('=== Errors ===', errors.length ? errors : 'none')
}

const report = {
  page: page_,
  size: `${wide}x${high}@${dense}x`,
  keys: KEYS,
  secs,
  moments,
  errors,
  consoleState: consoleState.slice(-10),
}
writeFileSync(join(out, 'memory.json'), JSON.stringify(report, null, 2))
console.log(`\nSaved ${join(out, 'memory.json')}`)

if (!await soon(context.close().then(() => true), 15000)) spawnSync('pkill', ['-9', '-f', kept])
server.close()
if (FRESH) rmSync(kept, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 })
process.exit(errors.length ? 1 : 0)
