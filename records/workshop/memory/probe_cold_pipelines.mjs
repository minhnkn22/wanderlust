// Read-only diagnostic probe for C (Part 2): "what is compiled when" on a --cold first visit.
// Measures MTLCompilerService CPU before ANY draw (ahead.js early link only), during boot/_step_warm(),
// room/forecourt, Dewey Street 32 s drive, Bubuey's, and Bush Street — plus exact counts of
// first-ever program draws vs new (program, FBO-format, VAO-layout, blend/depth/cull, mode) Metal pipelines,
// and correlation of >33ms / >100ms frames with new pipelines vs background ahead.js compilation.
//
// Optional flag: --pause-bg-drive pauses ahead.js background setTimeout ticks during the 32 s Dewey drive
// to isolate background MTLCompilerService contention from first-draw pipeline compilation.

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
const pageDir = arg('--page', join(process.env.HOME, 'Wanderlust-native/play-browser/page/story'))
const port = Number(arg('--port', '8074'))
const outFile = arg('--out', '')
const warm = args.includes('--warm')
const pauseBgDrive = args.includes('--pause-bg-drive')
const dpr = Number(arg('--dpr', '1'))
const seed = warm ? 0 : Number(arg('--seed', String((((Date.now() ^ (process.pid * 2654435761)) >>> 0) % 899999) + 100001)))
const atum = process.env.ATUM ?? join(process.cwd(), 'places/bixby/atum')

function parsePsTimeSec(s) {
  const p = s.trim().split(':').map(Number)
  if (p.some(Number.isNaN)) return 0
  return p.length === 2 ? p[0] * 60 + p[1] : p.length === 3 ? p[0] * 3600 + p[1] * 60 + p[2] : 0
}
const mtlBase = new Map(), mtlPeak = new Map()
const sampleMtl = (init = false) => {
  try {
    for (const line of execFileSync('ps', ['-axo', 'pid=,time=,comm='], { encoding: 'utf8' }).split('\n')) {
      if (!line.includes('MTLCompilerService')) continue
      const m = line.trim().match(/^(\d+)\s+([\d:.]+)\s+(.*)$/)
      if (!m) continue
      const pid = Number(m[1]), sec = parsePsTimeSec(m[2])
      if (init) mtlBase.set(pid, sec)
      if (sec > (mtlPeak.get(pid) ?? 0)) mtlPeak.set(pid, sec)
    }
  } catch {}
}
const mtlCpuSec = () => {
  sampleMtl(false)
  let sum = 0
  for (const [pid, pk] of mtlPeak) sum += Math.max(0, pk - (mtlBase.get(pid) ?? 0))
  return Number(sum.toFixed(2))
}
sampleMtl(true)
const mtlTimer = setInterval(() => sampleMtl(false), 250)
const mtlPhases = {}
let mtlPrev = 0
const markMtl = (name) => { const now = mtlCpuSec(); mtlPhases[name] = Number((now - mtlPrev).toFixed(2)); mtlPrev = now }

const { handler } = await import(pathToFileURL(join(atum, 'tools/play/web/serve.mjs')))
const server = createServer(handler(pageDir))
await new Promise((r) => server.listen(port, '127.0.0.1', r))
const profileDir = mkdtempSync(join(tmpdir(), 'probe-cold-'))
const FLAGS = ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist', '--enable-precise-memory-info', '--mute-audio']
const context = await chromium.launchPersistentContext(profileDir, {
  viewport: { width: 1280, height: 720 }, deviceScaleFactor: dpr, channel: 'chrome', headless: true, args: FLAGS,
})
const page = context.pages()[0] ?? (await context.newPage())
const errors = []
page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text().slice(0, 200)) })
page.on('pageerror', (e) => errors.push(String(e).slice(0, 200)))

await page.addInitScript(({ seed, pauseBgDrive }) => {
  const proto = WebGL2RenderingContext.prototype
  const oCreateShader = proto.createShader
  const oShaderSource = proto.shaderSource
  const oCreateProgram = proto.createProgram
  const oLinkProgram = proto.linkProgram
  const oGetProgramParameter = proto.getProgramParameter
  const oUseProgram = proto.useProgram
  const oCreateFramebuffer = proto.createFramebuffer
  const oBindFramebuffer = proto.bindFramebuffer
  const oFramebufferTexture2D = proto.framebufferTexture2D
  const oFramebufferRenderbuffer = proto.framebufferRenderbuffer
  const oCreateTexture = proto.createTexture
  const oBindTexture = proto.bindTexture
  const oTexImage2D = proto.texImage2D
  const oTexStorage2D = proto.texStorage2D
  const oCreateRenderbuffer = proto.createRenderbuffer
  const oBindRenderbuffer = proto.bindRenderbuffer
  const oRenderbufferStorage = proto.renderbufferStorage
  const oRenderbufferStorageMultisample = proto.renderbufferStorageMultisample
  const oCreateVertexArray = proto.createVertexArray
  const oBindVertexArray = proto.bindVertexArray
  const oEnableVertexAttribArray = proto.enableVertexAttribArray
  const oDisableVertexAttribArray = proto.disableVertexAttribArray
  const oVertexAttribPointer = proto.vertexAttribPointer
  const oVertexAttribIPointer = proto.vertexAttribIPointer
  const oVertexAttribDivisor = proto.vertexAttribDivisor
  const oEnable = proto.enable
  const oDisable = proto.disable
  const oBlendFunc = proto.blendFunc
  const oBlendFuncSeparate = proto.blendFuncSeparate
  const oBlendEquation = proto.blendEquation
  const oBlendEquationSeparate = proto.blendEquationSeparate
  const oDepthFunc = proto.depthFunc
  const oDepthMask = proto.depthMask
  const oColorMask = proto.colorMask
  const oCullFace = proto.cullFace
  const oDrawArrays = proto.drawArrays
  const oDrawElements = proto.drawElements
  const oDrawArraysInstanced = proto.drawArraysInstanced
  const oDrawElementsInstanced = proto.drawElementsInstanced
  const oDrawRangeElements = proto.drawRangeElements

  // Optional background pause hook for ahead.js (setTimeout(turn, 30) only when window.__pauseAheadBg is true).
  if (pauseBgDrive) {
    const oSetTimeout = window.setTimeout
    const held = []
    window.__setPauseAheadBg = (on) => {
      window.__pauseAheadBg = on
      if (!on) while (held.length) { const [fn, d] = held.shift(); oSetTimeout.call(window, fn, d) }
    }
    window.setTimeout = function (fn, delay, ...rest) {
      if (window.__pauseAheadBg && delay === 30 && typeof fn === 'function' && String(fn).includes('step()')) {
        held.push([fn, delay])
        return 0
      }
      return oSetTimeout.call(this, fn, delay, ...rest)
    }
  }

  const salt = seed > 0 ? (seed * 1e-9).toFixed(9) : ''
  const shKind = new WeakMap()
  const progIds = new WeakMap()
  let nextProg = 1, nextFbo = 1, nextTex = 1, nextRb = 1, nextVao = 1
  const texFmt = new WeakMap()
  const rbFmt = new WeakMap()
  const fboMap = new WeakMap()
  const vaoMap = new WeakMap()
  const seenProgs = new Set()
  const seenPipes = new Set()
  const progPipeCounts = new Map()

  const ctxState = new WeakMap()
  const getCtx = (gl) => {
    let s = ctxState.get(gl)
    if (!s) {
      const defVao = { enabled: 0, attribs: new Array(16).fill('') }
      s = {
        prog: 0, fbo: null, defVao, vao: defVao,
        tex: new Map(), rb: null,
        blend: 0, blendF: '1,0,1,0', blendE: '32774,32774',
        depthT: 0, depthF: 513, depthM: 1,
        cull: 0, cullM: 1029, stencil: 0, cm: '1111',
      }
      ctxState.set(gl, s)
    }
    return s
  }

  const probe = window.__probe = {
    phase: 'boot_ahead',
    seed,
    vsSalted: 0, fsSalted: 0,
    phases: {},
    frameLog: [],
    curFrame: { aheadLinks: 0, godotLinks: 0, aheadSettles: 0, newProgs: 0, newPipes: 0, draws: 0, drawMs: 0, linkMs: 0, settleMs: 0 },
  }
  const ph = (name = probe.phase) => (probe.phases[name] ??= {
    aheadLinks: 0, godotLinks: 0, aheadSettles: 0, linkMs: 0, settleMs: 0,
    draws: 0, newProgs: 0, newPipes: 0, drawMs: 0, newProgDrawMs: 0, newPipeDrawMs: 0,
    maxDrawMs: 0, drawsOver5ms: 0,
  })

  proto.createShader = function (kind) {
    const sh = oCreateShader.call(this, kind)
    if (sh) shKind.set(sh, kind)
    return sh
  }
  proto.shaderSource = function (sh, text) {
    if (salt && typeof text === 'string' && (text.match(/\bvoid\s+main\s*\(\s*\)\s*\{/g) ?? []).length === 1) {
      const k = shKind.get(sh)
      if (k === 35633 && text.includes('gl_Position')) {
        text = text.replace(/\bvoid\s+main\s*\(\s*\)\s*\{/, 'void _cold_main() {') +
          `\nvoid main() { _cold_main(); if (gl_Position.w < -1.0e35) gl_Position.w += ${salt}; }\n`
        probe.vsSalted++
      } else if (k === 35632 && /\bout\s+(?:highp\s+|mediump\s+|lowp\s+)?vec4\s+frag_color\s*;/.test(text)) {
        text = text.replace(/\bvoid\s+main\s*\(\s*\)\s*\{/, 'void _cold_main() {') +
          `\nvoid main() { _cold_main();\n#if !defined(MODE_RENDER_DEPTH) && !defined(RENDER_MATERIAL) && !defined(RENDER_MOTION_VECTORS)\nif (gl_FragCoord.w < -1.0e35) frag_color.a += ${salt};\n#endif\n}\n`
        probe.fsSalted++
      }
    }
    return oShaderSource.call(this, sh, text)
  }
  proto.createProgram = function () {
    const p = oCreateProgram.call(this)
    if (p) progIds.set(p, nextProg++)
    return p
  }
  proto.linkProgram = function (p) {
    const t0 = performance.now()
    const r = oLinkProgram.call(this, p)
    const dt = performance.now() - t0
    const cur = ph()
    const isAhead = !p?.parts
    if (isAhead) { cur.aheadLinks++; probe.curFrame.aheadLinks++ }
    else { cur.godotLinks++; probe.curFrame.godotLinks++ }
    cur.linkMs += dt; probe.curFrame.linkMs += dt
    return r
  }
  proto.getProgramParameter = function (p, pname) {
    const t0 = performance.now()
    const r = oGetProgramParameter.call(this, p, pname)
    const dt = performance.now() - t0
    if (pname === 0x8B82 || pname === 0x91B1) { // LINK_STATUS or COMPLETION_STATUS_KHR
      const cur = ph()
      if (pname === 0x8B82 && !p?.parts) { cur.aheadSettles++; probe.curFrame.aheadSettles++ }
      cur.settleMs += dt; probe.curFrame.settleMs += dt
    }
    return r
  }
  proto.useProgram = function (p) {
    getCtx(this).prog = p ? (progIds.get(p) ?? 0) : 0
    return oUseProgram.call(this, p)
  }
  proto.createFramebuffer = function () { const f = oCreateFramebuffer.call(this); if (f) fboMap.set(f, { id: nextFbo++, att: new Map() }); return f }
  proto.bindFramebuffer = function (t, f) { if (t === 36160 || t === 36009) getCtx(this).fbo = f ? fboMap.get(f) : null; return oBindFramebuffer.call(this, t, f) }
  proto.createTexture = function () { const t = oCreateTexture.call(this); if (t) texFmt.set(t, '0'); return t }
  proto.bindTexture = function (t, tex) { getCtx(this).tex.set(t, tex); return oBindTexture.call(this, t, tex) }
  proto.texImage2D = function (...a) {
    const tex = getCtx(this).tex.get(a[0])
    if (tex && a.length >= 3) texFmt.set(tex, `T:${a[2]}`)
    return oTexImage2D.apply(this, a)
  }
  proto.texStorage2D = function (...a) {
    const tex = getCtx(this).tex.get(a[0])
    if (tex) texFmt.set(tex, `TS:${a[2]}`)
    return oTexStorage2D.apply(this, a)
  }
  proto.createRenderbuffer = function () { const r = oCreateRenderbuffer.call(this); if (r) rbFmt.set(r, '0'); return r }
  proto.bindRenderbuffer = function (t, r) { getCtx(this).rb = r; return oBindRenderbuffer.call(this, t, r) }
  proto.renderbufferStorage = function (t, fmt, w, h) {
    const r = getCtx(this).rb; if (r) rbFmt.set(r, `R:${fmt}:1`)
    return oRenderbufferStorage.call(this, t, fmt, w, h)
  }
  proto.renderbufferStorageMultisample = function (t, samp, fmt, w, h) {
    const r = getCtx(this).rb; if (r) rbFmt.set(r, `R:${fmt}:${samp}`)
    return oRenderbufferStorageMultisample.call(this, t, samp, fmt, w, h)
  }
  proto.framebufferTexture2D = function (t, att, tt, tex, lvl) {
    const f = getCtx(this).fbo
    if (f) { if (tex) f.att.set(att, texFmt.get(tex) ?? 'T:?'); else f.att.delete(att) }
    return oFramebufferTexture2D.call(this, t, att, tt, tex, lvl)
  }
  proto.framebufferRenderbuffer = function (t, att, rbt, rb) {
    const f = getCtx(this).fbo
    if (f) { if (rb) f.att.set(att, rbFmt.get(rb) ?? 'R:?'); else f.att.delete(att) }
    return oFramebufferRenderbuffer.call(this, t, att, rbt, rb)
  }
  proto.createVertexArray = function () { const v = oCreateVertexArray.call(this); if (v) vaoMap.set(v, { enabled: 0, attribs: new Array(16).fill('') }); return v }
  proto.bindVertexArray = function (v) {
    const s = getCtx(this)
    s.vao = (v && vaoMap.has(v)) ? vaoMap.get(v) : s.defVao
    return oBindVertexArray.call(this, v)
  }
  proto.enableVertexAttribArray = function (i) { if (i < 16) getCtx(this).vao.enabled |= (1 << i); return oEnableVertexAttribArray.call(this, i) }
  proto.disableVertexAttribArray = function (i) { if (i < 16) getCtx(this).vao.enabled &= ~(1 << i); return oDisableVertexAttribArray.call(this, i) }
  proto.vertexAttribPointer = function (i, sz, ty, norm, str, off) {
    if (i < 16) getCtx(this).vao.attribs[i] = `f${sz}_${ty}_${norm ? 1 : 0}_${str}`
    return oVertexAttribPointer.call(this, i, sz, ty, norm, str, off)
  }
  proto.vertexAttribIPointer = function (i, sz, ty, str, off) {
    if (i < 16) getCtx(this).vao.attribs[i] = `i${sz}_${ty}_${str}`
    return oVertexAttribIPointer.call(this, i, sz, ty, str, off)
  }
  proto.vertexAttribDivisor = function (i, d) {
    if (i < 16) getCtx(this).vao.attribs[i] = (getCtx(this).vao.attribs[i].split('d')[0]) + (d ? `d${d}` : '')
    return oVertexAttribDivisor.call(this, i, d)
  }
  proto.enable = function (c) { const s = getCtx(this); if (c === 3042) s.blend = 1; else if (c === 2929) s.depthT = 1; else if (c === 2884) s.cull = 1; else if (c === 2960) s.stencil = 1; return oEnable.call(this, c) }
  proto.disable = function (c) { const s = getCtx(this); if (c === 3042) s.blend = 0; else if (c === 2929) s.depthT = 0; else if (c === 2884) s.cull = 0; else if (c === 2960) s.stencil = 0; return oDisable.call(this, c) }
  proto.blendFunc = function (a, b) { getCtx(this).blendF = `${a},${b},${a},${b}`; return oBlendFunc.call(this, a, b) }
  proto.blendFuncSeparate = function (a, b, c, d) { getCtx(this).blendF = `${a},${b},${c},${d}`; return oBlendFuncSeparate.call(this, a, b, c, d) }
  proto.blendEquation = function (a) { getCtx(this).blendE = `${a},${a}`; return oBlendEquation.call(this, a) }
  proto.blendEquationSeparate = function (a, b) { getCtx(this).blendE = `${a},${b}`; return oBlendEquationSeparate.call(this, a, b) }
  proto.depthFunc = function (a) { getCtx(this).depthF = a; return oDepthFunc.call(this, a) }
  proto.depthMask = function (a) { getCtx(this).depthM = a ? 1 : 0; return oDepthMask.call(this, a) }
  proto.colorMask = function (r, g, b, a) { getCtx(this).cm = `${r?1:0}${g?1:0}${b?1:0}${a?1:0}`; return oColorMask.call(this, r, g, b, a) }
  proto.cullFace = function (a) { getCtx(this).cullM = a; return oCullFace.call(this, a) }

  const onDraw = (gl, mode, fn) => {
    const s = getCtx(gl)
    const fboKey = s.fbo ? [...s.fbo.att.entries()].sort((a, b) => a[0] - b[0]).map(([k, v]) => `${k}=${v}`).join(',') : 'DEF'
    let vaoKey = ''
    for (let i = 0; i < 16; i++) if (s.vao.enabled & (1 << i)) vaoKey += `${i}:${s.vao.attribs[i]};`
    const stKey = `${s.blend ? s.blendF + '/' + s.blendE : 0}|${s.depthT ? s.depthF : 0},${s.depthM}|${s.cull ? s.cullM : 0}|${s.cm}|${mode}`
    const pipeKey = `${s.prog}|${fboKey}|${vaoKey}|${stKey}`
    const isNewProg = s.prog > 0 && !seenProgs.has(s.prog)
    const isNewPipe = s.prog > 0 && !seenPipes.has(pipeKey)
    if (isNewProg) seenProgs.add(s.prog)
    if (isNewPipe) {
      seenPipes.add(pipeKey)
      progPipeCounts.set(s.prog, (progPipeCounts.get(s.prog) ?? 0) + 1)
    }
    const t0 = performance.now()
    const r = fn()
    const dt = performance.now() - t0
    const cur = ph()
    cur.draws++
    cur.drawMs += dt
    if (dt > cur.maxDrawMs) cur.maxDrawMs = dt
    if (dt > 5) cur.drawsOver5ms++
    if (isNewProg) { cur.newProgs++; cur.newProgDrawMs += dt; probe.curFrame.newProgs++ }
    if (isNewPipe) { cur.newPipes++; cur.newPipeDrawMs += dt; probe.curFrame.newPipes++ }
    probe.curFrame.draws++
    probe.curFrame.drawMs += dt
    return r
  }
  proto.drawArrays = function (m, ...r) { return onDraw(this, m, () => oDrawArrays.call(this, m, ...r)) }
  proto.drawElements = function (m, ...r) { return onDraw(this, m, () => oDrawElements.call(this, m, ...r)) }
  proto.drawArraysInstanced = function (m, ...r) { return onDraw(this, m, () => oDrawArraysInstanced.call(this, m, ...r)) }
  proto.drawElementsInstanced = function (m, ...r) { return onDraw(this, m, () => oDrawElementsInstanced.call(this, m, ...r)) }
  proto.drawRangeElements = function (m, ...r) { return onDraw(this, m, () => oDrawRangeElements.call(this, m, ...r)) }

  window.__probeSummary = () => {
    const dist = {}
    for (const c of progPipeCounts.values()) dist[c] = (dist[c] ?? 0) + 1
    return {
      uniqueProgramsDrawn: seenProgs.size,
      uniquePipelinesDrawn: seenPipes.size,
      pipelinesPerProgramHistogram: dist,
    }
  }

  let lastT = 0
  const tick = (t) => {
    if (lastT) {
      const dt = t - lastT
      const f = probe.curFrame
      if (probe.phase === 'dewey_drive' || probe.phase === 'room_forecourt' || dt > 33) {
        probe.frameLog.push({
          phase: probe.phase, dt: Number(dt.toFixed(1)),
          np: f.newProgs, npi: f.newPipes, al: f.aheadLinks, as: f.aheadSettles, gl: f.godotLinks,
          dms: Number(f.drawMs.toFixed(1)), lms: Number(f.linkMs.toFixed(1)), sms: Number(f.settleMs.toFixed(1)),
        })
      }
      probe.curFrame = { aheadLinks: 0, godotLinks: 0, aheadSettles: 0, newProgs: 0, newPipes: 0, draws: 0, drawMs: 0, linkMs: 0, settleMs: 0 }
    }
    lastT = t
    requestAnimationFrame(tick)
  }
  requestAnimationFrame(tick)
}, { seed, pauseBgDrive })

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
const setPhase = (name) => page.evaluate((n) => { window.__probe.phase = n }, name)
const t0 = Date.now()
await page.goto(`http://127.0.0.1:${port}/`, { waitUntil: 'commit' })

// Checkpoint 1: ahead.js `early` finished (BEFORE Godot draws anything!)
await page.waitForFunction(() => window.atumAhead && window.atumAhead.all > 0 && window.atumAhead.done >= window.atumAhead.all, null, { timeout: 180000 })
const aheadDoneMs = Date.now() - t0
markMtl('boot_ahead_only')
const afterAheadProbe = await page.evaluate(() => ({ ...window.__probe.phases.boot_ahead, ahead: { all: atumAhead.all, done: atumAhead.done, taken: atumAhead.taken } }))
await setPhase('boot_godot_warm')

// Checkpoint 2: curtain open & ready
await page.waitForFunction(() => window.curtain === 'open' && window.storyState?.ready === true, null, { timeout: 180000 })
const readyMs = Date.now() - t0
markMtl('boot_godot_warm')
await setPhase('room_forecourt')

// Checkpoint 3: room -> door -> forecourt -> board car
await page.focus('#canvas')
for (let i = 0; i < 3; i++) { await page.keyboard.press('Enter'); await sleep(250) }
await page.keyboard.down('KeyW'); await sleep(1300); await page.keyboard.up('KeyW'); await sleep(150)
await page.keyboard.press('KeyE'); await sleep(1100)
await page.keyboard.down('KeyW'); await sleep(4000); await page.keyboard.up('KeyW'); await sleep(250)
for (let tries = 0; tries < 8 && !(await page.evaluate(() => window.storyState?.seated)); tries++) {
  if (tries) { await page.keyboard.down('KeyW'); await sleep(700); await page.keyboard.up('KeyW') }
  await page.keyboard.press('KeyF')
  for (let i = 0; i < 120; i++) { await sleep(100); if (await page.evaluate(() => window.storyState?.seated)) break }
}
await sleep(2500)
markMtl('room_forecourt')

// Checkpoint 4: Dewey Street 32 s drive (4 x 8 s)
await setPhase('dewey_drive')
if (pauseBgDrive) await page.evaluate(() => window.__setPauseAheadBg?.(true))
await page.keyboard.down('KeyW'); await sleep(1500); await page.keyboard.up('KeyW'); await sleep(200)
await page.keyboard.press('KeyG'); await sleep(400)
const deweyChunks = []
for (let k = 0; k < 4; k++) {
  await sleep(8000)
  const st = await page.evaluate(() => window.storyState)
  deweyChunks.push({ m: Number((st?.drivenMetres ?? 0).toFixed(0)), ahead: await page.evaluate(() => ({ done: atumAhead.done, taken: atumAhead.taken, waited: atumAhead.waited, hurried: atumAhead.hurried, missed: atumAhead.missed })) })
}
if (pauseBgDrive) await page.evaluate(() => window.__setPauseAheadBg?.(false))
markMtl('dewey_drive')

// Checkpoint 5: Bubuey's & Bush Street (skip if --pause-bg-drive quick A/B)
if (!pauseBgDrive) {
  await setPhase('bubueys')
  await page.evaluate(() => window.storyDebug?.walkToAnchor('sm/bubueys', 'bay'))
  await sleep(4500)
  await page.keyboard.press('KeyF'); await sleep(400)
  await page.evaluate(() => window.storyDebug?.walkToAnchor('sm/bubueys', 'counter'))
  await sleep(2000)
  markMtl('bubueys')

  await setPhase('bush_curtain')
  const tBush = Date.now()
  await page.evaluate(() => window.storyDebug?.jumpScene('sf_bush'))
  await page.waitForFunction(() => window.storyState?.activeScene === 'sf_bush' && !window.storyState?.changing, null, { timeout: 120000 })
  const bushCurtainMs = Date.now() - tBush
  markMtl('bush_curtain')

  await setPhase('bush_post')
  await sleep(4000)
  markMtl('bush_post')
  deweyChunks.push({ bushCurtainMs })
}

clearInterval(mtlTimer)
const totalMtl = mtlCpuSec()
const result = await page.evaluate(() => {
  const deweyFrames = window.__probe.frameLog.filter((f) => f.phase === 'dewey_drive')
  const dts = deweyFrames.map((f) => f.dt).sort((a, b) => a - b)
  const over33 = deweyFrames.filter((f) => f.dt > 33)
  const over100 = deweyFrames.filter((f) => f.dt > 100)
  const over33WithNewPipe = over33.filter((f) => f.npi > 0).length
  const over33WithAhead = over33.filter((f) => f.al > 0 || f.as > 0).length
  const over33WithGodotLink = over33.filter((f) => f.gl > 0).length
  const over100Detail = over100.slice(0, 20)
  const allOver100 = window.__probe.frameLog.filter((f) => f.dt > 100 && f.phase !== 'boot_ahead' && f.phase !== 'boot_godot_warm')
  return {
    vsSalted: window.__probe.vsSalted,
    fsSalted: window.__probe.fsSalted,
    phases: window.__probe.phases,
    summary: window.__probeSummary(),
    aheadFinal: { all: atumAhead.all, done: atumAhead.done, taken: atumAhead.taken, waited: atumAhead.waited, hurried: atumAhead.hurried, missed: atumAhead.missed },
    deweyStats: {
      frames: dts.length,
      medianMs: dts[dts.length >> 1] ?? 0,
      p95Ms: dts[Math.floor(dts.length * 0.95)] ?? 0,
      maxMs: dts[dts.length - 1] ?? 0,
      over33: over33.length,
      over33WithNewPipe,
      over33WithAhead,
      over33WithGodotLink,
      over100: over100.length,
      over100Detail,
    },
    postBootOver100Count: allOver100.length,
    postBootOver100ByPhase: allOver100.reduce((a, f) => { a[f.phase] = (a[f.phase] ?? 0) + 1; return a }, {}),
    postBootOver100Top15: allOver100.slice().sort((a, b) => b.dt - a.dt).slice(0, 15),
  }
})

const out = {
  warm, pauseBgDrive, dpr, seed, aheadDoneMs, readyMs,
  mtlCompilerCpuSec: totalMtl, mtlPhases,
  afterAheadProbe, deweyChunks, ...result, errors,
}
const text = JSON.stringify(out, null, 2)
if (outFile) writeFileSync(outFile, text)
console.log(text)

const closed = await Promise.race([context.close().then(() => true), sleep(8000).then(() => false)])
if (!closed) spawnSync('pkill', ['-9', '-f', profileDir])
server.close()
rmSync(profileDir, { recursive: true, force: true })
process.exit(errors.length ? 1 : 0)
