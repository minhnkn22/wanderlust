// Shaders and Metal/WebGL render pipelines made ahead, by screen density and by occasion. Godot makes each program when something is first drawn with it, and on macOS ANGLE/Metal
// also compiles a specialized MTLRenderPipelineState on the first draw with each (program, FBO formats, VAO vertex layout, blend/depth/cull, mode) tuple. This links only the shaders
// for the active screen density and occasion, pre-warms their recorded pipeline states via 0-pixel degenerate draws behind curtains (leaving GL state untouched), and throttles
// background compilation during open play so driving frames stay smooth on a first visit.
//
// Recording: set `window.atumAheadRecord = true` before the page begins, call `atumAhead.seen()` when the first picture is there, and `atumAhead.at(name)` whenever the occasion
// changes (e.g. 'drive', 'town', 'bubueys', 'big_sur', 'sf', 'sf_bush', 'evening'). Save `atumAhead.list()` as programs.json.
//
// In play:
//   atumAhead.at(names)           current occasion(s) while recording (default 'drive' after seen())
//   atumAhead.soon(names, urgent) compile & warm standby programs for occasion(s); resolves when done or cancelled
//   atumAhead.over(names)         end occasion(s) and delete unclaimed programs belonging only to ended occasions
//   atumAhead.prefer(name)        remember the current place for the next reload so it prepares before Santa Monica
//   atumAhead.pending(names)      how many standby/in-flight programs or pipelines for occasion(s) are not ready yet
//   atumAhead.progress(names)     { done, total } across program links and pipeline warms for occasion(s)
//   atumAhead.readyFor(names)     true when pending(names) === 0
(() => {
  const gl = WebGL2RenderingContext.prototype
  const {
    activeTexture, attachShader, bindBuffer, bindBufferBase, bindBufferRange, bindFramebuffer, bindRenderbuffer,
    bindTexture, bindVertexArray, blendEquation, blendEquationSeparate, blendFunc, blendFuncSeparate, bufferData,
    checkFramebufferStatus, colorMask, compileShader, createBuffer, createFramebuffer, createProgram,
    createRenderbuffer, createShader, createTexture, createVertexArray, cullFace, deleteBuffer, deleteFramebuffer,
    deleteProgram, deleteRenderbuffer, deleteShader, deleteSync, deleteTexture, deleteVertexArray, depthFunc,
    depthMask, detachShader, disable, disableVertexAttribArray, drawArrays, drawArraysInstanced, drawBuffers,
    drawElements, drawElementsInstanced, drawRangeElements, enable, enableVertexAttribArray, fenceSync, flush,
    framebufferRenderbuffer, framebufferTexture2D, getActiveUniform, getError, getExtension, getIndexedParameter,
    getActiveAttrib, getAttribLocation, getVertexAttrib, vertexAttrib4fv, vertexAttribI4iv, vertexAttribI4uiv,
    getParameter, getProgramInfoLog, getProgramParameter, getShaderInfoLog, getShaderParameter, getSyncParameter,
    getUniformLocation, isEnabled, linkProgram, renderbufferStorage, renderbufferStorageMultisample, scissor,
    shaderSource, texImage2D, texStorage2D, transformFeedbackVaryings, uniform1i, useProgram, vertexAttribDivisor,
    vertexAttribIPointer, vertexAttribPointer, viewport,
  } = gl
  const open = HTMLCanvasElement.prototype.getContext
  const TOGETHER = 32, LATER = 2, BOOT_PIPE_BATCH = 96, URGENT_PIPE_BATCH = 64
  const PLAY_TICK_MS = 80, FAST_TICK_MS = 4, PLAY_FRAME_FLOOR_MS = 22, MAX_PLAY_POSTPONE = 4
  const PREFER_KEY = 'atumAheadPlace'
  // Bit 1 = ordinary screen (dpr <= 1), bit 2 = dense / Retina screen (dpr > 1, renderer.js uses HDR).
  const BIT = (globalThis.devicePixelRatio ?? 1) > 1 ? 2 : 1
  const VALID_TYPES = new Set([5120, 5121, 5122, 5123, 5124, 5125, 5126, 5131, 0x8368, 0x8D9F])
  const INT_TYPES = new Set([5120, 5121, 5122, 5123, 5124, 5125])
  const SAMPLER_TYPES = new Set([
    0x8B5E, 0x8B5F, 0x8B60, 0x8B62, 0x8DC1, 0x8DC4, 0x8DC5,
    0x8DC9, 0x8DCA, 0x8DCB, 0x8DCF, 0x8DD1, 0x8DD2, 0x8DD3, 0x8DD7,
  ])

  const lines = [], line = new Map(), shaders = [], known = new Map(), programs = [], listed = new Map(), asked = new Map(), extensions = new Set(), order = new Set()
  const occasions = ['early', 'drive'], occIndex = new Map([['early', 0], ['drive', 1]])
  // Pipeline state tables (populated during recording, or loaded in play for degenerate pre-warm draws).
  const recFbos = [], recFboMap = new Map()
  const recVaos = [], recVaoMap = new Map()
  const recStates = [], recStateMap = new Map()
  const rowPipes = new WeakMap() // row -> Array<[fboIdx, vaoIdx, stateIdx, densityMask]>
  const rowPipeMap = new WeakMap() // row -> Map<string, tuple>

  const intern = (arr, map, obj) => {
    const key = JSON.stringify(obj)
    let idx = map.get(key)
    if (idx === undefined) { idx = arr.push(obj) - 1; map.set(key, idx) }
    return idx
  }
  const addRowPipe = (row, fi, vi, si, dMask = BIT) => {
    let map = rowPipeMap.get(row)
    if (!map) { map = new Map(); rowPipeMap.set(row, map) }
    const k = `${fi}:${vi}:${si}`
    const prev = map.get(k)
    if (prev) { prev[3] |= dMask; return }
    const tuple = [fi, vi, si, dMask]
    map.set(k, tuple)
    let list = rowPipes.get(row)
    if (!list) { list = []; rowPipes.set(row, list) }
    list.push(tuple)
  }

  const occBit = (name, create = false) => {
    if (!name) return 0
    let idx = occIndex.get(name)
    if (idx === undefined) {
      if (!create || occasions.length >= 30) return 0
      idx = occasions.push(name) - 1
      occIndex.set(name, idx)
    }
    return 1 << idx
  }
  const occMask = (names, create = false) => {
    if (!names) return 0
    const arr = Array.isArray(names) ? names : String(names).split(/[\s,]+/)
    let mask = 0
    for (const one of arr) if (one) mask |= occBit(one, create)
    return mask
  }

  let given = null, watching = true, recording = !!window.atumAheadRecord, where = 2 // default 'drive' after seen()
  // What is ready (key -> [[program, row], ...]), what is being linked, what waits to be linked, and compact standby rows for this density.
  const made = new Map(), under = [], waiting = [], standby = [], waiters = []
  const pipeQueue = [] // Array<{ program, row, pipe: [fi, vi, si], urgent: boolean }>
  // Shader hashes expected to be handed from ahead (skip duplicate compile in gl.compileShader), and refused by this GPU.
  const expected = new Set(), refused = new Set()
  let home = null, settle = null, drop = null, enqueue = null, kick = null, releaseSource = null, queuePipes = null
  let activeMask = 3, urgentMask = 0, scheduled = false, bootDone = false, playPostponed = 0, warmDisabled = false
  let lastRaf = 0, lastFrameMs = 16.7, steadyFrameMs = 16.7
  const rafWindow = [16.7, 16.7, 16.7, 16.7]
  const isHidden = () => !!globalThis.document?.hidden
  if (typeof requestAnimationFrame === 'function') {
    const rafTick = (t) => {
      if (!isHidden()) {
        if (lastRaf) {
          const dt = t - lastRaf
          if (dt > 0) {
            lastFrameMs = dt
            if (dt < 250) {
              rafWindow.push(dt)
              if (rafWindow.length > 8) rafWindow.shift()
              const sorted = rafWindow.slice().sort((a, b) => a - b)
              steadyFrameMs = sorted[sorted.length >> 1]
            }
          }
        }
        lastRaf = t
      } else {
        lastRaf = 0
      }
      requestAnimationFrame(rafTick)
    }
    requestAnimationFrame(rafTick)
  }
  if (typeof globalThis.document?.addEventListener === 'function') {
    globalThis.document.addEventListener('visibilitychange', () => {
      if (!isHidden()) { lastRaf = 0; if (kick) kick() }
    })
  }

  const meta = new WeakMap() // row -> { queued, ready, taken, pipesTotal, pipesDone }
  const stateOf = (row) => {
    let s = meta.get(row)
    if (!s) {
      const p = rowPipes.get(row)
      s = { queued: false, ready: false, taken: false, pipesTotal: p ? p.length : 0, pipesDone: 0 }
      meta.set(row, s)
    }
    return s
  }

  const progressMask = (mask) => {
    if (!mask || recording || !home) return { done: 0, total: 0 }
    let done = 0, total = 0
    for (const row of standby) {
      if ((row[3] & mask) === 0) continue
      const st = stateOf(row)
      const pt = warmDisabled ? 0 : st.pipesTotal
      total += 1 + pt
      if (st.taken) done += 1 + pt
      else {
        if (st.ready) done += 1
        done += Math.min(st.pipesDone, pt)
      }
    }
    return { done, total }
  }
  const pendingMask = (mask) => {
    const p = progressMask(mask)
    return Math.max(0, p.total - p.done)
  }
  const checkWaiters = () => {
    for (let i = waiters.length - 1; i >= 0; i--) {
      if (pendingMask(waiters[i][0] & activeMask) === 0) { const [, res] = waiters.splice(i, 1)[0]; res() }
    }
  }

  function at(...names) {
    const flat = names.flat()
    const mask = occMask(flat.join(' '), true)
    where = mask || 2
  }
  function prefer(name) {
    try {
      const cleaned = String(name ?? '').split(/[\s,]+/).filter((n) => n && n !== 'early' && n !== 'sm')
      if (!cleaned.length || (cleaned.length === 1 && cleaned[0] === 'drive')) globalThis.localStorage?.removeItem(PREFER_KEY)
      else globalThis.localStorage?.setItem(PREFER_KEY, cleaned.join(' '))
    } catch {}
  }
  function readPrefer() {
    try { return globalThis.localStorage?.getItem(PREFER_KEY) || '' } catch { return '' }
  }
  function soon(names, urgent = false) {
    const mask = occMask(names, false)
    if (!mask || recording || !home) return Promise.resolve()
    activeMask |= mask
    if (urgent) urgentMask |= mask
    if (urgent && waiting.length) {
      // Promote already-queued rows for this urgent occasion ahead of background work.
      const front = [], rest = []
      for (const row of waiting) ((row[3] & mask) !== 0 ? front : rest).push(row)
      waiting.length = 0
      waiting.push(...front, ...rest)
    }
    if (urgent && pipeQueue.length) {
      const front = [], rest = []
      for (const item of pipeQueue) {
        if ((item.row[3] & mask) !== 0) { item.urgent = true; front.push(item) }
        else rest.push(item)
      }
      pipeQueue.length = 0
      pipeQueue.push(...front, ...rest)
    }
    for (const row of standby) {
      if ((row[3] & mask) === 0) continue
      const st = stateOf(row)
      if (!st.taken && !st.queued) enqueue(row, urgent)
    }
    if (kick) kick()
    if (pendingMask(mask) === 0) return Promise.resolve()
    return new Promise((res) => waiters.push([mask, res]))
  }
  function over(names) {
    const mask = occMask(names, false)
    if (!mask || recording || !home) return
    activeMask &= ~mask
    urgentMask &= ~mask
    for (let i = waiting.length - 1; i >= 0; i--) {
      const row = waiting[i]
      if ((row[3] & activeMask) === 0) {
        waiting.splice(i, 1)
        stateOf(row).queued = false
        drop([row[0], row[1]], false)
      }
    }
    for (let i = pipeQueue.length - 1; i >= 0; i--) {
      if ((pipeQueue[i].row[3] & activeMask) === 0) pipeQueue.splice(i, 1)
    }
    for (const [key, arr] of made) {
      for (let i = arr.length - 1; i >= 0; i--) {
        const [program, row] = arr[i]
        if ((row[3] & activeMask) === 0) {
          deleteProgram.call(home, program)
          const st = stateOf(row)
          st.queued = false
          st.ready = false
          st.pipesDone = 0
          arr.splice(i, 1)
        }
      }
      if (!arr.length) made.delete(key)
    }
    checkWaiters()
  }
  function pending(names) { return pendingMask(occMask(names, false)) }
  function progress(names) { return progressMask(occMask(names, false)) }
  function readyFor(names) { return pending(names) === 0 }

  const told = window.atumAhead = {
    all: 0, done: 0, taken: 0, waited: 0, hurried: 0, missed: 0, again: 0,
    pipesAll: 0, pipesDone: 0, pipesWarmed: 0, pipesSkipped: 0,
    // Only the early links block entry. Leave spare time inside a quarter
    // second for the final batch and the event-loop turn that follows it.
    bootBudgetMs: 180, syncTimeoutMs: 2000,
    list, begin, at, soon, over, prefer, pending, progress, readyFor,
    seen: () => { watching = false; if (!recording) setTimeout(() => over('early'), 22000) },
    ready: Promise.resolve(),
  }

  const mark = (text) => {
    let a = 0xdeadbeef, b = 0x41c6ce57
    for (let i = 0; i < text.length; i++) { const c = text.charCodeAt(i); a = Math.imul(a ^ c, 2654435761); b = Math.imul(b ^ c, 1597334677) }
    return `${(a >>> 0).toString(36)}${(b >>> 0).toString(36)}${text.length.toString(36)}`
  }
  // A shader is thousands of lines of which all but some are in every other: only where each stretch of known lines begins and how long it is.
  const write = (text) => {
    const runs = []
    for (const one of text.split('\n')) {
      let at = line.get(one)
      if (at === undefined) { at = lines.push(one) - 1; line.set(one, at) }
      if (runs.length && runs.at(-2) + runs.at(-1) === at) runs[runs.length - 1]++
      else runs.push(at, 1)
    }
    return runs
  }
  const read = (runs) => { const out = []; for (let i = 0; i < runs.length; i += 2) for (let k = 0; k < runs[i + 1]; k++) out.push(lines[runs[i] + k]); return out.join('\n') }
  const note = (kind, key, text) => {
    let at = known.get(key)
    if (at === undefined) { at = shaders.push([kind, write(text), key]) - 1; known.set(key, at) }
    return at
  }
  const keep = (key, row) => { if (listed.has(key)) listed.get(key).push(row); else listed.set(key, [row]) }
  const named = (vertex, fragment, varyings, mode) => `${vertex} ${fragment} ${varyings?.length ? `${varyings} ${mode}` : ''}`
  const nameIn = (row) => named(shaders[row[0]][2], shaders[row[1]][2], row[4], row[5])
  const nameOf = (program) => {
    const [vertex, fragment] = [35633, 35632].map((kind) => program.parts?.find((s) => s.kind === kind)?.key)
    return named(vertex, fragment, program.varyings, program.mode)
  }

  function list() {
    const all = [...new Set([...programs.filter((row) => (row[3] & 1) !== 0), ...order, ...programs, ...waiting])]
    const earlyCount = all.filter((row) => (row[3] & 1) !== 0).length
    const clean = all.map((r) => (r.length > 4 ? [r[0], r[1], r[2], r[3], r[4], r[5]] : [r[0], r[1], r[2], r[3]]))
    const out = { version: 2, context: given, extensions: [...extensions], first: earlyCount, occasions, lines, shaders, programs: clean }
    if (recFbos.length || recVaos.length || recStates.length) {
      const byProgram = all.map((r) => rowPipes.get(r) ?? [])
      if (byProgram.some((p) => p.length)) out.pipelines = { fbos: recFbos, vaos: recVaos, states: recStates, byProgram }
    }
    return JSON.stringify(out)
  }

  // Load the list for the active screen density and queue its early + drive (or reloaded place) programs.
  function begin(canvas, text) {
    let plan = JSON.parse(text)
    text = null
    recording = !!window.atumAheadRecord
    const on = open.call(canvas, 'webgl2', { ...plan.context, powerPreference: 'high-performance' })
    if (!on) return
    for (const name of plan.extensions) getExtension.call(on, name)
    const side = getExtension.call(on, 'KHR_parallel_shader_compile')
    given ??= plan.context

    const isV2 = plan.version === 2 || Array.isArray(plan.occasions)
    if (isV2 && Array.isArray(plan.occasions)) {
      for (const name of plan.occasions) occBit(name, true)
    }
    const planFirst = Math.min(plan.first ?? plan.programs.length, plan.programs.length)
    const normalized = plan.programs.map((r, idx) => {
      if (isV2 && r.length >= 4 && typeof r[2] === 'number') return r.length > 4 ? [r[0], r[1], r[2], r[3], r[4], r[5]] : [r[0], r[1], r[2], r[3]]
      const occ = idx < planFirst ? 1 : 2
      return r.length > 2 ? [r[0], r[1], 3, occ, r[2], r[3]] : [r[0], r[1], 3, occ]
    })
    if (isV2 && plan.first !== undefined) {
      for (let i = planFirst; i < normalized.length; i++) {
        if ((normalized[i][3] & 1) !== 0) normalized[i][3] = (normalized[i][3] & ~1) | 2
      }
    }

    // Load recorded pipeline state tables if present.
    let playFbos = [], playVaos = [], playStates = []
    if (plan.pipelines && Array.isArray(plan.pipelines.byProgram)) {
      const { fbos = [], vaos = [], states = [], byProgram } = plan.pipelines
      if (recording) {
        const fMap = fbos.map((f) => intern(recFbos, recFboMap, f))
        const vMap = vaos.map((v) => intern(recVaos, recVaoMap, v))
        const sMap = states.map((s) => intern(recStates, recStateMap, s))
        for (let i = 0; i < normalized.length; i++) {
          const listP = byProgram[i]
          if (!Array.isArray(listP)) continue
          for (const p of listP) {
            if (!Array.isArray(p) || p.length < 3) continue
            const [fi, vi, si, dm] = p
            if (fMap[fi] !== undefined && vMap[vi] !== undefined && sMap[si] !== undefined) {
              addRowPipe(normalized[i], fMap[fi], vMap[vi], sMap[si], typeof dm === 'number' ? dm : 3)
            }
          }
        }
      } else {
        playFbos = fbos
        playVaos = vaos
        playStates = states
        for (let i = 0; i < normalized.length; i++) {
          const listP = byProgram[i]
          if (!Array.isArray(listP) || !listP.length) continue
          const matched = listP.filter((p) => Array.isArray(p) && p.length >= 3 && (p.length < 4 || (p[3] & BIT) !== 0))
          if (matched.length) rowPipes.set(normalized[i], matched)
        }
      }
    }

    // Reload in the middle of the trip (or in the evening): prefer the saved occasion(s) before Santa Monica 'drive'.
    const preferName = recording ? '' : readPrefer()
    const preferMask = preferName ? (occMask(preferName, false) & ~1) : 0
    const usePrefer = !recording && preferMask !== 0 && preferMask !== 2
    activeMask = usePrefer ? (1 | preferMask) : 3
    urgentMask = usePrefer ? preferMask : 0

    const keys = new Array(plan.shaders.length), live = new Map(), uses = new Map()
    if (recording) {
      for (const [i, one] of plan.lines.entries()) { lines.push(one); line.set(one, i) }
      for (const one of plan.shaders) {
        const i = shaders.push(one) - 1
        if (one[2]) known.set(one[2], i)
      }
      for (const row of normalized) {
        programs.push(row)
        keep(nameIn(row), row)
      }
    } else {
      // Keep only rows matching this screen density, and pack their shader run-lists into typed arrays so standby uses ~1 MB instead of ~30 MB.
      const keepRows = normalized.filter((r) => (r[2] & BIT) !== 0)
      const usedShaders = new Set()
      for (const r of keepRows) { usedShaders.add(r[0]); usedShaders.add(r[1]) }
      const usedLines = new Uint8Array(plan.lines.length)
      const Runs = plan.lines.length < 65536 ? Uint16Array : Uint32Array
      shaders.length = plan.shaders.length
      for (const idx of usedShaders) {
        const [kind, runs, key] = plan.shaders[idx]
        const packed = new Runs(runs)
        shaders[idx] = [kind, packed, key]
        for (let k = 0; k < packed.length; k += 2) {
          for (let j = 0; j < packed[k + 1]; j++) usedLines[packed[k] + j] = 1
        }
      }
      lines.length = plan.lines.length
      for (let i = 0; i < plan.lines.length; i++) lines[i] = usedLines[i] ? plan.lines[i] : ''
      // Standby holds all non-early-only rows (including 'drive' in multi-occasion lists) so they can be dropped on departure and rebuilt on return.
      const keepStandbyMask = (usePrefer || occasions.length > 2) ? ~1 : ~3
      for (const row of keepRows) if ((row[3] & keepStandbyMask) !== 0) standby.push(row)
    }
    plan = null

    enqueue = (row, front = false) => {
      const st = stateOf(row)
      if (st.queued || st.taken || !shaders[row[0]] || !shaders[row[1]]) return
      st.queued = true
      for (const p of [row[0], row[1]]) {
        uses.set(p, (uses.get(p) ?? 0) + 1)
        if (shaders[p]?.[2]) expected.add(shaders[p][2])
      }
      if (front) waiting.unshift(row)
      else waiting.push(row)
    }

    const densityRows = normalized.filter((r) => (r[2] & BIT) !== 0)
    const earlyRows = densityRows.filter((r) => (r[3] & 1) !== 0)
    const secondaryBit = usePrefer ? preferMask : 2
    const secondaryRows = densityRows.filter((r) => (r[3] & 1) === 0 && (r[3] & secondaryBit) !== 0)
    // Boot mask covers early (+ reloaded occasion(s) on mid-trip/evening reload); on fresh start, drive warms immediately after behind the opening cards.
    const bootPipeMask = usePrefer ? (1 | preferMask) : 1
    told.all = earlyRows.length
    told.pipesAll = 0
    told.pipesDone = 0
    for (const row of earlyRows) {
      enqueue(row, false)
      if (!recording) told.pipesAll += stateOf(row).pipesTotal
    }
    for (const row of secondaryRows) {
      enqueue(row, false)
      if (!recording && usePrefer) told.pipesAll += stateOf(row).pipesTotal
    }

    const shader = (i) => {
      if (live.has(i)) return live.get(i)
      const [kind, runs, key] = shaders[i], words = read(runs), it = createShader.call(on, kind)
      keys[i] = key ?? mark(words)
      shaderSource.call(on, it, words)
      compileShader.call(on, it)
      live.set(i, it)
      return it
    }

    // Scratch resources for 0-pixel Metal/ANGLE pipeline pre-warm draws, cleaned up on context loss or finish.
    let warmBuf = null, warmUbo = null, warmVao = null, warmSync = null, warmSyncAt = 0
    warmDisabled = false
    const fboCache = new Map() // fboIdx -> { fbo, objs } | null
    const drainErrors = () => { if (typeof getError === 'function') for (let i = 0; i < 8 && getError.call(on) !== 0; i++); }
    const tfActiveUnpaused = () => typeof getParameter === 'function' && !!getParameter.call(on, 0x8E24) && !getParameter.call(on, 0x8E23)
    // A VAO doesn't remember constants for its disabled arrays. Skinning
    // and instancing can read a signed or unsigned integer constant instead
    // of WebGL's default floating-point vector. Check once per linked program.
    const inputs = new WeakMap()
    const layoutFor = (program, vao) => {
      if (!getActiveAttrib || !getAttribLocation) return []
      let attrs = inputs.get(program)
      if (!attrs) {
        attrs = []
        const n = getProgramParameter.call(on, program, 0x8B89) // ACTIVE_ATTRIBUTES
        for (let i = 0; i < n; ++i) {
          const a = getActiveAttrib.call(on, program, i)
          if (!a) continue
          const loc = getAttribLocation.call(on, program, a.name)
          if (loc < 0) continue
          const signed = a.type === 5124 || (a.type >= 0x8B53 && a.type <= 0x8B55)
          const unsigned = a.type === 5125 || (a.type >= 0x8DC6 && a.type <= 0x8DC8)
          // Matrix columns occupy consecutive locations (including matCxR).
          const columns = a.type >= 0x8B5A && a.type <= 0x8B5C ? a.type - 0x8B58
            : a.type >= 0x8B65 && a.type <= 0x8B6A ? 2 + ((a.type - 0x8B65) >> 1) : 1
          for (let k = 0; k < columns; ++k) attrs.push([loc + k, signed ? -1 : unsigned ? 1 : 0])
        }
        inputs.set(program, attrs)
      }
      const constants = []
      for (const [loc, kind] of attrs) {
        const row = vao.find(a => a[0] === loc)
        if (row) {
          // The integral storage enums alternate signed and unsigned.
          if ((row[1] ? ((row[3] & 1) ? 1 : -1) : 0) !== kind) return null
        } else {
          if (!getVertexAttrib || !vertexAttrib4fv || !vertexAttribI4iv || !vertexAttribI4uiv) return null
          constants.push([loc, kind])
        }
      }
      return constants
    }
    const floatDefault = new Float32Array([0, 0, 0, 1])
    const signedDefault = new Int32Array([0, 0, 0, 1])
    const unsignedDefault = new Uint32Array([0, 0, 0, 1])
    const bindUniqueSamplers = (program) => {
      if (program._samplerUnits === undefined) {
        program._samplerUnits = 0
        program._samplerLocs = []
        if (typeof getActiveUniform === 'function' && typeof uniform1i === 'function' && typeof getUniformLocation === 'function') {
          const n = getProgramParameter.call(on, program, 0x8B86) || 0
          const byType = new Map()
          let nextUnit = 0
          for (let i = 0; i < n; i++) {
            const info = getActiveUniform.call(on, program, i)
            if (!info || !SAMPLER_TYPES.has(info.type)) continue
            let unit = byType.get(info.type)
            if (unit === undefined) { unit = nextUnit++; byType.set(info.type, unit) }
            const base = info.name.replace(/\[0\]$/, '')
            for (let k = 0; k < Math.max(1, info.size || 1); k++) {
              const loc = getUniformLocation.call(on, program, k === 0 ? info.name : `${base}[${k}]`)
              if (loc) program._samplerLocs.push([loc, unit])
            }
          }
          program._samplerUnits = nextUnit
        }
      }
      for (const [loc, unit] of program._samplerLocs) if (unit !== 0) uniform1i.call(on, loc, unit)
      return program._samplerUnits
    }
    const resetSamplers = (program) => {
      if (!program?._samplerLocs?.length || typeof uniform1i !== 'function') return
      for (const [loc, unit] of program._samplerLocs) if (unit !== 0) uniform1i.call(on, loc, 0)
    }

    const getScratchFbo = (fi) => {
      const desc = playFbos[fi]
      if (!desc) return null
      if (desc.def) return { fbo: null, drawBufs: null }
      if (fboCache.has(fi)) return fboCache.get(fi)
      if (typeof createFramebuffer !== 'function' || typeof checkFramebufferStatus !== 'function') {
        fboCache.set(fi, null); return null
      }
      const objs = []
      let fbo = null
      const prevTex = typeof getParameter === 'function' ? getParameter.call(on, 0x8069) : null
      const prevRb = typeof getParameter === 'function' ? getParameter.call(on, 0x8CA7) : null
      const prevDrawFbo = typeof getParameter === 'function' ? getParameter.call(on, 0x8CA6) : null
      try {
        drainErrors()
        fbo = createFramebuffer.call(on)
        bindFramebuffer.call(on, 36009, fbo)
        for (const [att, kind, fmt, samp] of desc.att ?? []) {
          if (kind === 'R') {
            const rb = createRenderbuffer.call(on)
            objs.push(['R', rb])
            bindRenderbuffer.call(on, 36161, rb)
            if (samp > 1 && typeof renderbufferStorageMultisample === 'function') {
              renderbufferStorageMultisample.call(on, 36161, samp, fmt, 1, 1)
            } else {
              renderbufferStorage.call(on, 36161, fmt, 1, 1)
            }
            framebufferRenderbuffer.call(on, 36009, att, 36161, rb)
          } else {
            const tex = createTexture.call(on)
            objs.push(['T', tex])
            bindTexture.call(on, 3553, tex)
            texStorage2D.call(on, 3553, 1, fmt, 1, 1)
            framebufferTexture2D.call(on, 36009, att, 3553, tex, 0)
          }
        }
        if (Array.isArray(desc.bufs) && typeof drawBuffers === 'function') {
          drawBuffers.call(on, desc.bufs)
        }
        const ok = checkFramebufferStatus.call(on, 36009) === 36053 && (typeof getError !== 'function' || getError.call(on) === 0)
        if (!ok) {
          for (const [k, o] of objs) (k === 'R' ? deleteRenderbuffer : deleteTexture).call(on, o)
          if (fbo) deleteFramebuffer.call(on, fbo)
          drainErrors()
          fboCache.set(fi, null)
          return null
        }
        const entry = { fbo, objs }
        fboCache.set(fi, entry)
        return entry
      } catch {
        for (const [k, o] of objs) try { (k === 'R' ? deleteRenderbuffer : deleteTexture).call(on, o) } catch {}
        if (fbo) try { deleteFramebuffer.call(on, fbo) } catch {}
        drainErrors()
        fboCache.set(fi, null)
        return null
      } finally {
        try {
          if (typeof bindFramebuffer === 'function') bindFramebuffer.call(on, 36009, prevDrawFbo)
          if (typeof bindTexture === 'function') bindTexture.call(on, 3553, prevTex)
          if (typeof bindRenderbuffer === 'function') bindRenderbuffer.call(on, 36161, prevRb)
        } catch {}
      }
    }

    const warmBatch = (maxCount, began, slice) => {
      if (on.isContextLost() || tfActiveUnpaused()) return 0
      if (typeof getParameter !== 'function' || typeof isEnabled !== 'function' || typeof drawArrays !== 'function') return 0
      const hasIdx = typeof getIndexedParameter === 'function' && typeof bindBufferBase === 'function'
      let saved = null
      let lastVao = -1, lastFbo = -1, ran = 0
      const ensureSaved = () => {
        if (saved) return
        saved = {
          prog: getParameter.call(on, 0x8B8D),
          vao: getParameter.call(on, 0x85B5),
          drawFbo: getParameter.call(on, 0x8CA6),
          arrBuf: getParameter.call(on, 0x8894),
          ubo: getParameter.call(on, 0x8A28),
          ubo0: hasIdx ? getIndexedParameter.call(on, 0x8A28, 0) : null,
          ubo0Start: hasIdx ? getIndexedParameter.call(on, 0x8A29, 0) : 0,
          ubo0Size: hasIdx ? getIndexedParameter.call(on, 0x8A2A, 0) : 0,
          vp: getParameter.call(on, 0x0BA2),
          scOn: isEnabled.call(on, 0x0C11),
          sc: getParameter.call(on, 0x0C10),
          bOn: isEnabled.call(on, 0x0BE2),
          bSrcRgb: getParameter.call(on, 0x80C9),
          bDstRgb: getParameter.call(on, 0x80C8),
          bSrcA: getParameter.call(on, 0x80CB),
          bDstA: getParameter.call(on, 0x80CA),
          bEqRgb: getParameter.call(on, 0x8009),
          bEqA: getParameter.call(on, 0x883D),
          dOn: isEnabled.call(on, 0x0B71),
          dFunc: getParameter.call(on, 0x0B74),
          dMask: getParameter.call(on, 0x0B72),
          cOn: isEnabled.call(on, 0x0B44),
          cMode: getParameter.call(on, 0x0B45),
          sOn: isEnabled.call(on, 0x0B90),
          cm: getParameter.call(on, 0x0C23),
          disc: isEnabled.call(on, 0x8C89),
          actTex: typeof activeTexture === 'function' ? getParameter.call(on, 0x84E0) : 0x84C0,
          texUnits: new Map(),
        }
        drainErrors()
        if (!warmBuf) {
          warmBuf = createBuffer.call(on)
          bindBuffer.call(on, 34962, warmBuf)
          bufferData.call(on, 34962, new Uint8Array(4096), 35044)
        }
        if (hasIdx) {
          if (!warmUbo) {
            warmUbo = createBuffer.call(on)
            bindBuffer.call(on, 0x8A11, warmUbo)
            bufferData.call(on, 0x8A11, new Uint8Array(65536), 35044)
          }
          bindBufferBase.call(on, 0x8A11, 0, warmUbo)
        }
        if (!warmVao) warmVao = createVertexArray.call(on)
        bindVertexArray.call(on, warmVao)
        bindBuffer.call(on, 34962, warmBuf)
        viewport.call(on, 0, 0, 1, 1)
        enable.call(on, 0x0C11)
        scissor.call(on, 0, 0, 0, 0)
        disable.call(on, 0x8C89)
      }
      const unbindUnits = (count) => {
        if (count <= 0 || typeof activeTexture !== 'function' || typeof bindTexture !== 'function') return
        for (let u = 0; u < count; u++) {
          if (saved.texUnits.has(u)) continue
          activeTexture.call(on, 0x84C0 + u)
          const t2 = getParameter.call(on, 0x8069)
          const ta = getParameter.call(on, 0x8C1D)
          const tc = getParameter.call(on, 0x8514)
          saved.texUnits.set(u, [t2, ta, tc])
          if (t2) bindTexture.call(on, 0x0DE1, null)
          if (ta) bindTexture.call(on, 0x8C1A, null)
          if (tc) bindTexture.call(on, 0x8513, null)
        }
      }
      let drewOk = 0
      try {
        while (pipeQueue.length && ran < maxCount && (ran === 0 || performance.now() - began < slice)) {
          const item = pipeQueue.shift()
          const st = stateOf(item.row)
          if (st.taken) continue
          const [fi, vi, si] = item.pipe
          const vaoDesc = playVaos[vi], stDesc = playStates[si]
          let valid = !!(item.program && vaoDesc && stDesc)
          if (valid) {
            for (const a of vaoDesc) {
              const [loc, isInt, size, type, , stride] = a
              if (loc < 0 || loc >= 16 || size < 1 || size > 4 || !VALID_TYPES.has(type) || stride < 0 || stride > 512 || (isInt && !INT_TYPES.has(type))) {
                valid = false; break
              }
            }
          }
          const constants = valid ? layoutFor(item.program, vaoDesc) : null
          const fboEntry = constants ? getScratchFbo(fi) : null
          if (!fboEntry) {
            told.pipesSkipped++
            st.pipesDone++
            if ((item.row[3] & bootPipeMask) !== 0) told.pipesDone = Math.min(told.pipesDone + 1, told.pipesAll)
            ran++
            continue
          }
          ensureSaved()
          const changed = []
          let ok = true, boundProg = false
          try {
            if (vi !== lastVao) {
              for (let i = 0; i < 16; i++) disableVertexAttribArray.call(on, i)
              for (const [loc, isInt, size, type, norm, stride, div] of vaoDesc) {
                enableVertexAttribArray.call(on, loc)
                if (isInt) vertexAttribIPointer.call(on, loc, size, type, stride, 0)
                else vertexAttribPointer.call(on, loc, size, type, !!norm, stride, 0)
                if (typeof vertexAttribDivisor === 'function') vertexAttribDivisor.call(on, loc, div || 0)
              }
              lastVao = vi
            }
            if (fi !== lastFbo) {
              bindFramebuffer.call(on, 36009, fboEntry.fbo)
              lastFbo = fi
            }
            const [bOn, bF, bE, dOn, dF, dM, cOn, cM, sOn, cm, mode] = stDesc
            if (bOn) {
              enable.call(on, 0x0BE2)
              blendFuncSeparate.call(on, bF[0], bF[1], bF[2], bF[3])
              blendEquationSeparate.call(on, bE[0], bE[1])
            } else disable.call(on, 0x0BE2)
            if (dOn) { enable.call(on, 0x0B71); depthFunc.call(on, dF) } else disable.call(on, 0x0B71)
            depthMask.call(on, !!dM)
            if (cOn) { enable.call(on, 0x0B44); cullFace.call(on, cM) } else disable.call(on, 0x0B44)
            if (sOn) enable.call(on, 0x0B90); else disable.call(on, 0x0B90)
            colorMask.call(on, !!(cm & 1), !!(cm & 2), !!(cm & 4), !!(cm & 8))
            useProgram.call(on, item.program)
            boundProg = true
            unbindUnits(bindUniqueSamplers(item.program))
            const count = mode === 0 ? 1 : (mode >= 1 && mode <= 3) ? 2 : 3
            for (const [loc, kind] of constants) {
              const prev = getVertexAttrib.call(on, loc, 0x8626) // CURRENT_VERTEX_ATTRIB
              if (!prev || prev.length !== 4) throw new Error('No generic attribute')
              const restore = prev instanceof Uint32Array ? vertexAttribI4uiv : prev instanceof Int32Array ? vertexAttribI4iv : vertexAttrib4fv
              const set = kind === 1 ? vertexAttribI4uiv : kind === -1 ? vertexAttribI4iv : vertexAttrib4fv
              if (set === restore) continue
              changed.push([loc, restore, prev])
              set.call(on, loc, kind === 1 ? unsignedDefault : kind === -1 ? signedDefault : floatDefault)
            }
            drawArrays.call(on, mode, 0, count)
          } catch {
            ok = false
          } finally {
            for (const [loc, restore, prev] of changed) restore.call(on, loc, prev)
            if (boundProg) try { resetSamplers(item.program) } catch {}
          }
          if (ok) drewOk++
          else told.pipesSkipped++
          st.pipesDone++
          if ((item.row[3] & bootPipeMask) !== 0) told.pipesDone = Math.min(told.pipesDone + 1, told.pipesAll)
          ran++
        }
        if (drewOk > 0) {
          const hadErr = typeof getError === 'function' && getError.call(on) !== 0
          if (hadErr) {
            drainErrors()
            told.pipesWarmed += drewOk - 1
            told.pipesSkipped++
          } else {
            told.pipesWarmed += drewOk
          }
        }
      } finally {
        if (saved) {
          try {
            if (saved.texUnits.size && typeof activeTexture === 'function' && typeof bindTexture === 'function') {
              for (const [u, [t2, ta, tc]] of saved.texUnits) {
                activeTexture.call(on, 0x84C0 + u)
                if (t2) bindTexture.call(on, 0x0DE1, t2)
                if (ta) bindTexture.call(on, 0x8C1A, ta)
                if (tc) bindTexture.call(on, 0x8513, tc)
              }
              activeTexture.call(on, saved.actTex)
            }
            useProgram.call(on, saved.prog)
            bindVertexArray.call(on, saved.vao)
            bindBuffer.call(on, 34962, saved.arrBuf)
            if (hasIdx) {
              if (saved.ubo0 && saved.ubo0Size > 0 && typeof bindBufferRange === 'function') bindBufferRange.call(on, 0x8A11, 0, saved.ubo0, saved.ubo0Start, saved.ubo0Size)
              else bindBufferBase.call(on, 0x8A11, 0, saved.ubo0)
            }
            if (typeof bindBuffer === 'function') bindBuffer.call(on, 0x8A11, saved.ubo)
            bindFramebuffer.call(on, 36009, saved.drawFbo)
            if (saved.vp) viewport.call(on, saved.vp[0], saved.vp[1], saved.vp[2], saved.vp[3])
            if (saved.sc) scissor.call(on, saved.sc[0], saved.sc[1], saved.sc[2], saved.sc[3])
            if (saved.scOn) enable.call(on, 0x0C11); else disable.call(on, 0x0C11)
            if (saved.bOn) enable.call(on, 0x0BE2); else disable.call(on, 0x0BE2)
            if (saved.bSrcRgb !== undefined) blendFuncSeparate.call(on, saved.bSrcRgb, saved.bDstRgb, saved.bSrcA, saved.bDstA)
            if (saved.bEqRgb !== undefined) blendEquationSeparate.call(on, saved.bEqRgb, saved.bEqA)
            if (saved.dOn) enable.call(on, 0x0B71); else disable.call(on, 0x0B71)
            if (saved.dFunc !== undefined) depthFunc.call(on, saved.dFunc)
            if (saved.dMask !== undefined) depthMask.call(on, !!saved.dMask)
            if (saved.cOn) enable.call(on, 0x0B44); else disable.call(on, 0x0B44)
            if (saved.cMode !== undefined) cullFace.call(on, saved.cMode)
            if (saved.sOn) enable.call(on, 0x0B90); else disable.call(on, 0x0B90)
            if (saved.cm) colorMask.call(on, !!saved.cm[0], !!saved.cm[1], !!saved.cm[2], !!saved.cm[3])
            if (saved.disc) enable.call(on, 0x8C89); else disable.call(on, 0x8C89)
          } catch {}
        }
      }
      return ran
    }

    const freeWarm = () => {
      if (!on.isContextLost()) {
        if (warmSync && typeof deleteSync === 'function') deleteSync.call(on, warmSync)
        if (warmVao && typeof deleteVertexArray === 'function') deleteVertexArray.call(on, warmVao)
        if (warmBuf && typeof deleteBuffer === 'function') deleteBuffer.call(on, warmBuf)
        if (warmUbo && typeof deleteBuffer === 'function') deleteBuffer.call(on, warmUbo)
        for (const entry of fboCache.values()) {
          if (!entry) continue
          for (const [k, o] of entry.objs ?? []) (k === 'R' ? deleteRenderbuffer : deleteTexture).call(on, o)
          if (entry.fbo) deleteFramebuffer.call(on, entry.fbo)
        }
      }
      warmSync = null; warmSyncAt = 0; warmVao = null; warmBuf = null; warmUbo = null; fboCache.clear()
    }
    const giveUpWarm = () => {
      warmDisabled = true
      pipeQueue.length = 0
      told.pipesDone = told.pipesAll
      freeWarm()
      checkWaiters()
    }

    let finish
    told.ready = new Promise((then) => { finish = then })
    home = on

    releaseSource = () => {
      if (recording) return
      lines.length = 0; line.clear(); shaders.length = 0; known.clear(); programs.length = 0; listed.clear(); order.clear(); keys.length = 0; standby.length = 0
    }
    // Keep only shader run-lists and source lines still referenced by untaken standby rows.
    const compactSource = () => {
      if (recording) return
      const keep = standby.filter((r) => !stateOf(r).taken)
      standby.length = 0
      if (!keep.length) return releaseSource()
      standby.push(...keep)
      const keepShaders = new Set()
      for (const r of standby) { keepShaders.add(r[0]); keepShaders.add(r[1]) }
      const keepLines = new Uint8Array(lines.length)
      for (let i = 0; i < shaders.length; i++) {
        if (!keepShaders.has(i)) shaders[i] = undefined
        else if (shaders[i]) {
          const runs = shaders[i][1]
          for (let k = 0; k < runs.length; k += 2) for (let j = 0; j < runs[k + 1]; j++) keepLines[runs[k] + j] = 1
        }
      }
      for (let i = 0; i < lines.length; i++) if (!keepLines[i]) lines[i] = ''
    }
    const forget = () => {
      home = null
      bootDone = true
      freeWarm()
      if (!on.isContextLost()) {
        for (const entries of made.values()) for (const [program] of entries) deleteProgram.call(on, program)
        for (const [program] of under) deleteProgram.call(on, program)
        for (const shader of live.values()) deleteShader.call(on, shader)
      }
      made.clear(); expected.clear(); waiting.length = under.length = pipeQueue.length = 0; uses.clear(); live.clear()
      while (waiters.length) waiters.pop()[1]()
      releaseSource()
      finish()
    }
    canvas.addEventListener('webglcontextlost', forget)

    queuePipes = (program, row) => {
      if (recording || warmDisabled) return
      const pipes = rowPipes.get(row)
      if (!pipes?.length) return
      const isUrg = (!bootDone && (row[3] & bootPipeMask) !== 0) || (row[3] & urgentMask) !== 0
      for (const pipe of pipes) pipeQueue.push({ program, row, pipe, urgent: isUrg })
    }

    let ended = 0, bootLinksDoneAt = 0
    drop = (parts, countEarly = true) => {
      if (countEarly) told.done = Math.min(++ended, told.all)
      for (const p of parts) {
        const left = (uses.get(p) ?? 1) - 1
        if (left <= 0) {
          uses.delete(p)
          if (live.has(p)) { deleteShader.call(on, live.get(p)); live.delete(p) }
        } else uses.set(p, left)
      }
    }
    settle = ([program, key, parts, row]) => {
      // Detach shaders once linked so ANGLE/Metal can free shader ASTs and IR immediately when deleted.
      for (const p of parts) if (live.has(p)) detachShader.call(on, program, live.get(p))
      const st = stateOf(row)
      if (getProgramParameter.call(on, program, on.LINK_STATUS)) {
        if (!recording && (row[3] & activeMask) === 0) {
          deleteProgram.call(on, program)
          st.queued = false
          st.ready = false
          st.pipesDone = 0
        } else {
          st.ready = true
          made.set(key, [...(made.get(key) ?? []), [program, row]])
          queuePipes(program, row)
        }
      } else {
        deleteProgram.call(on, program)
        st.queued = false
        st.ready = false
        st.pipesDone = st.pipesTotal
        st.taken = true
        for (const p of parts) refused.add(keys[p])
      }
      drop(parts, (row[3] & 1) !== 0)
    }

    const turn = () => {
      scheduled = false
      try { if (home === on) step() } catch (why) { console.warn('No more shaders ahead:', why); forget() }
    }
    kick = () => {
      if (!scheduled && !isHidden() && home === on && (waiting.length || under.length || pipeQueue.length || warmSync)) {
        scheduled = true
        const fast = !bootDone || urgentMask !== 0
        setTimeout(turn, fast ? FAST_TICK_MS : PLAY_TICK_MS)
      }
    }
    const step = () => {
      if (on.isContextLost()) return forget()
      // Poll any in-flight GPU fence before submitting more pipeline warm draws.
      if (warmSync) {
        const status = typeof getSyncParameter === 'function' ? getSyncParameter.call(on, warmSync, 0x9114) : 0x9119
        if (status === 0x9119 || status === 0x911A) { // SIGNALED (or ALREADY_SIGNALED)
          if (typeof deleteSync === 'function') deleteSync.call(on, warmSync)
          warmSync = null
          warmSyncAt = 0
        } else if (status === 0 || performance.now() - warmSyncAt >= told.syncTimeoutMs) {
          giveUpWarm()
        }
      }
      // Poll parallel shader links (non-blocking) or settle one oldest program on Safari.
      if (side) {
        for (let i = 0; i < under.length; ) {
          if (getProgramParameter.call(on, under[i][0], side.COMPLETION_STATUS_KHR)) settle(under.splice(i, 1)[0])
          else if (performance.now() - under[i][4] > 60000) return forget()
          else i++
        }
      } else if (under.length) {
        settle(under.shift())
      }
      const isUrgent = urgentMask !== 0 && (
        waiting.some((r) => (r[3] & urgentMask) !== 0) ||
        under.some((u) => (u[3][3] & urgentMask) !== 0) ||
        pipeQueue.some((p) => (p.row[3] & urgentMask) !== 0)
      )
      if (!isUrgent) urgentMask = 0
      const behindCurtain = !bootDone || watching || isUrgent || window.curtain === 'shut'
      const openPlay = !behindCurtain
      if (openPlay && isHidden()) return
      const frameLimitMs = Math.max(PLAY_FRAME_FLOOR_MS, steadyFrameMs * 1.35)
      const frameSlow = openPlay && lastFrameMs > frameLimitMs
      let skipWork = false, singleItem = false
      if (frameSlow) {
        if (playPostponed < MAX_PLAY_POSTPONE) { playPostponed++; skipWork = true }
        else { playPostponed = 0; singleItem = true }
      } else {
        playPostponed = 0
      }
      const limit = !side ? 1 : behindCurtain ? TOGETHER : LATER
      const slice = !bootDone ? 12 : behindCurtain ? 14 : 2
      const began = performance.now()
      let didLink = false
      if (!skipWork) {
        while (waiting.length && under.length < limit && performance.now() - began < slice) {
          const row = waiting.shift(), [v, f, , , varyings, mode] = row
          const program = createProgram.call(on)
          attachShader.call(on, program, shader(v))
          attachShader.call(on, program, shader(f))
          if (recording) { known.set(keys[v], v); known.set(keys[f], f) }
          if (varyings) transformFeedbackVaryings.call(on, program, varyings, mode)
          linkProgram.call(on, program)
          const key = named(keys[v], keys[f], varyings, mode)
          under.push([program, key, [v, f], row, performance.now()])
          didLink = true
          if (singleItem) break
        }
      }
      // Pre-warm recorded Metal/ANGLE pipelines via 0-pixel degenerate draws, paced by fenceSync.
      if (!recording && !warmDisabled && !warmSync && pipeQueue.length && !skipWork && !(singleItem && didLink) && !tfActiveUnpaused()) {
        const batch = singleItem ? 1 : !bootDone ? BOOT_PIPE_BATCH : behindCurtain ? URGENT_PIPE_BATCH : 1
        const ran = warmBatch(batch, began, slice)
        if (ran > 0) {
          if (typeof fenceSync === 'function' && (openPlay || performance.now() - began >= slice)) {
            warmSync = fenceSync.call(on, 0x9117, 0)
            warmSyncAt = performance.now()
          }
          if (typeof flush === 'function') flush.call(on)
        }
      }
      checkWaiters()
      // Boot completion: once early links finish, allow up to bootBudgetMs for boot pipelines + secondary (drive/prefer) links & pipelines.
      if (!bootDone && ended >= told.all) {
        if (!bootLinksDoneAt) bootLinksDoneAt = performance.now()
        const bootWorkLeft =
          waiting.some((r) => (r[3] & bootPipeMask) !== 0) ||
          under.some((u) => (u[3][3] & bootPipeMask) !== 0) ||
          pipeQueue.some((p) => (p.row[3] & bootPipeMask) !== 0) ||
          warmSync !== null
        const budgetSpent = performance.now() - bootLinksDoneAt >= told.bootBudgetMs
        if (recording || !bootWorkLeft || budgetSpent) {
          bootDone = true
          finish()
        }
      }
      if (waiting.length || under.length || pipeQueue.length || warmSync) {
        if (!isHidden()) {
          scheduled = true
          const fast = !bootDone || isUrgent || (watching && under.length > 0)
          setTimeout(turn, fast ? FAST_TICK_MS : PLAY_TICK_MS)
        }
      } else if (!recording) {
        compactSource()
      }
    }
    turn()
  }

  // Recording-only GL state tracker (no-op overhead in play).
  const recState = new WeakMap()
  const recTexFmt = new WeakMap(), recRbFmt = new WeakMap(), recFboObj = new WeakMap(), recVaoObj = new WeakMap()
  const getRec = (ctx) => {
    let s = recState.get(ctx)
    if (!s) {
      const defVao = { en: 0, at: new Array(16).fill(null), div: new Uint16Array(16) }
      s = {
        prog: null, fbo: null, defVao, vao: defVao, tex: new Map(), rb: null,
        bOn: 0, bF: [1, 0, 1, 0], bE: [32774, 32774],
        dOn: 0, dF: 513, dM: 1, cOn: 0, cM: 1029, sOn: 0, cm: 15, disc: 0,
      }
      recState.set(ctx, s)
    }
    return s
  }
  const recordDraw = (ctx, mode, count) => {
    if (!recording || !count) return
    const s = getRec(ctx)
    if (s.disc || !s.prog?._row) return
    const row = s.prog._row
    row[2] |= BIT
    if (watching) row[3] = 1
    else if ((row[3] & 1) === 0) row[3] |= where
    order.add(row)
    const fboDesc = s.fbo
      ? {
          att: [...s.fbo.att.entries()].sort((a, b) => a[0] - b[0]).map(([att, info]) => [att, info[0], info[1], info[2]]),
          ...(s.fbo.bufs ? { bufs: s.fbo.bufs } : {}),
        }
      : { def: 1 }
    const vaoDesc = []
    for (let i = 0; i < 16; i++) {
      if ((s.vao.en & (1 << i)) && s.vao.at[i]) vaoDesc.push([i, ...s.vao.at[i], s.vao.div[i] || 0])
    }
    const stDesc = [s.bOn, s.bF, s.bE, s.dOn, s.dF, s.dM, s.cOn, s.cM, s.sOn, s.cm, mode]
    addRowPipe(row, intern(recFbos, recFboMap, fboDesc), intern(recVaos, recVaoMap, vaoDesc), intern(recStates, recStateMap, stDesc))
  }

  HTMLCanvasElement.prototype.getContext = function (kind, how) {
    if (kind === 'webgl2' && this.id === 'canvas' && how) given ??= { ...how }
    return open.call(this, kind, how)
  }
  gl.getExtension = function (name) { const it = getExtension.call(this, name); if (it) extensions.add(name); return it }
  gl.createShader = function (kind) { const it = createShader.call(this, kind); if (it) it.kind = kind; return it }
  gl.shaderSource = function (shader, text) { shader.words = text; shader.key = mark(text); shader.late = false }
  gl.compileShader = function (shader) {
    // One that is on the list is made with its program, not here, where Godot would wait for it alone. If this graphics card does not have it after all, the program says so when it is linked.
    if (this === home && expected.has(shader.key) && !refused.has(shader.key)) shader.late = true
    else now(this, shader)
  }
  const now = (on, shader) => { shader.late = false; shaderSource.call(on, shader, shader.words ?? read(shaders[known.get(shader.key)][1])); compileShader.call(on, shader) }
  gl.getShaderParameter = function (shader, what) { return shader.late && what === this.COMPILE_STATUS ? true : getShaderParameter.call(this, shader, what) }
  gl.getShaderInfoLog = function (shader) { return shader.late ? '' : getShaderInfoLog.call(this, shader) }
  gl.attachShader = function (program, shader) { (program.parts ??= []).push(shader); attachShader.call(this, program, shader) }
  gl.detachShader = function (program, shader) { program.parts = program.parts?.filter((s) => s !== shader); detachShader.call(this, program, shader) }
  gl.transformFeedbackVaryings = function (program, names, mode) { program.varyings = names; program.mode = mode; transformFeedbackVaryings.call(this, program, names, mode) }

  // One that is ready; or one that is being made, which is sooner there than a new one; or none, and then nobody else begins it.
  const claimed = (row) => {
    const st = stateOf(row)
    st.taken = true
    st.ready = false
    for (let i = pipeQueue.length - 1; i >= 0; i--) {
      if (pipeQueue[i].row === row) pipeQueue.splice(i, 1)
    }
    // After the last turn there may never be another occasion to compact the list.
    if (!recording && !waiting.length && !under.length && !pipeQueue.length && standby.length && standby.every((r) => stateOf(r).taken)) releaseSource()
  }
  const takeMade = (key) => {
    const arr = made.get(key)
    if (!arr?.length) return undefined
    const [one, row] = arr.shift()
    if (!arr.length) made.delete(key)
    if (row) claimed(row)
    return one
  }
  const hand = (key) => {
    const ready = takeMade(key)
    if (ready) return ready
    const atIdx = under.findIndex((one) => one[1] === key)
    if (atIdx >= 0) {
      told.waited++
      settle(under.splice(atIdx, 1)[0])
      checkWaiters()
      return takeMade(key)
    }
    const next = waiting.findIndex((row) => nameIn(row) === key)
    if (next >= 0) {
      told.hurried++
      const [row] = waiting.splice(next, 1)
      const st = stateOf(row)
      st.taken = true
      st.ready = false
      drop([row[0], row[1]], (row[3] & 1) !== 0)
      checkWaiters()
      if (recording) for (const i of [row[0], row[1]]) known.set(shaders[i][2], i)
      return undefined
    }
    if (!recording) {
      // If a standby row was never asked via soon(), mark it taken so pending() won't wait on it later.
      const stRow = standby.find((row) => !stateOf(row).taken && nameIn(row) === key)
      if (stRow) { claimed(stRow); checkWaiters() }
    }
    if (told.all) told.missed++
  }
  gl.linkProgram = function (program) {
    // Linked a second time, it is another program.
    if (program.ahead) { deleteProgram.call(this, program.ahead); program.ahead = undefined }
    const key = nameOf(program), ahead = this === home ? hand(key) : undefined, parts = program.parts ?? []
    if (ahead) {
      told.taken++
      program.ahead = ahead
      // Detach Godot's uncompiled shell shaders in play so they do not stay pinned on the unused shell program.
      if (!recording) {
        for (const s of parts) detachShader.call(this, program, s)
        program.parts = undefined
      }
    } else {
      program.untried = parts.filter((s) => s.late)
      for (const s of program.untried) now(this, s)
      linkProgram.call(this, program)
      if (!recording && getProgramParameter.call(this, program, this.LINK_STATUS)) {
        for (const s of parts) detachShader.call(this, program, s)
      }
    }
    if (recording) {
      // Godot makes some twice, one for each of two materials that came out the same.
      const turn = asked.get(key) ?? 0
      asked.set(key, turn + 1)
      let row = listed.get(key)?.[turn]
      if (!row && parts.length === 2) {
        const [v, f] = [35633, 35632].map((kind) => { const s = parts.find((one) => one.kind === kind); return note(kind, s.key, s.words) })
        row = program.varyings ? [v, f, BIT, watching ? 1 : where, program.varyings, program.mode] : [v, f, BIT, watching ? 1 : where]
        programs.push(row)
        keep(key, row)
      }
      if (row) {
        row[2] |= BIT
        if (watching) row[3] = 1
        else if ((row[3] & 1) === 0) row[3] |= where
        program._row = row
        order.add(row)
      }
      for (const s of parts) if (known.has(s.key)) s.words = undefined
    } else {
      for (const s of parts) s.words = undefined
    }
  }
  // What was not said when Godot asked about a shader is said here, if the program fails for it.
  gl.getProgramInfoLog = function (program) {
    const words = [getProgramInfoLog.call(this, program?.ahead ?? program)]
    for (const s of program?.untried ?? []) if (!getShaderParameter.call(this, s, this.COMPILE_STATUS)) words.push(getShaderInfoLog.call(this, s))
    return words.filter(Boolean).join('\n')
  }
  gl.deleteProgram = function (program) { if (program?.ahead) deleteProgram.call(this, program.ahead); deleteProgram.call(this, program) }
  gl.useProgram = function (program) {
    if (recording) {
      getRec(this).prog = program
      if (program?._row) {
        program._row[2] |= BIT
        if (watching) program._row[3] = 1
        else if ((program._row[3] & 1) === 0) program._row[3] |= where
      }
    }
    return useProgram.call(this, program?.ahead ?? program)
  }
  // Recording-only hooks for FBO, VAO, render state, and draw calls (fast single boolean check in play).
  if (createFramebuffer) gl.createFramebuffer = function () { const f = createFramebuffer.call(this); if (recording && f) recFboObj.set(f, { att: new Map(), bufs: null }); return f }
  if (bindFramebuffer) gl.bindFramebuffer = function (t, f) { if (recording && (t === 36160 || t === 36009)) getRec(this).fbo = f ? (recFboObj.get(f) ?? null) : null; return bindFramebuffer.call(this, t, f) }
  if (createTexture) gl.createTexture = function () { const t = createTexture.call(this); if (recording && t) recTexFmt.set(t, ['T', 0x8058, 1]); return t }
  if (bindTexture) gl.bindTexture = function (t, tex) { if (recording) getRec(this).tex.set(t, tex); return bindTexture.call(this, t, tex) }
  if (texImage2D) gl.texImage2D = function (...a) {
    if (recording && a.length >= 3) {
      const tex = getRec(this).tex.get(a[0])
      // Convert unsized WebGL1-style internalFormats to sized WebGL2 formats so texStorage2D works during warm-up.
      let fmt = a[2]
      if (fmt === 6408) fmt = 0x8058 // RGBA -> RGBA8
      else if (fmt === 6407) fmt = 0x8051 // RGB -> RGB8
      else if (fmt === 0x1902) fmt = 0x81A6 // DEPTH_COMPONENT -> DEPTH_COMPONENT24
      else if (fmt === 0x84F9) fmt = 0x88F0 // DEPTH_STENCIL -> DEPTH24_STENCIL8
      else if (fmt === 0x1903) fmt = 0x8229 // RED -> R8
      else if (fmt === 0x8227) fmt = 0x822B // RG -> RG8
      if (tex) recTexFmt.set(tex, ['T', fmt, 1])
    }
    return texImage2D.apply(this, a)
  }
  if (texStorage2D) gl.texStorage2D = function (...a) {
    if (recording && a.length >= 3) { const tex = getRec(this).tex.get(a[0]); if (tex) recTexFmt.set(tex, ['T', a[2], 1]) }
    return texStorage2D.apply(this, a)
  }
  if (createRenderbuffer) gl.createRenderbuffer = function () { const r = createRenderbuffer.call(this); if (recording && r) recRbFmt.set(r, ['R', 0x8058, 1]); return r }
  if (bindRenderbuffer) gl.bindRenderbuffer = function (t, r) { if (recording) getRec(this).rb = r; return bindRenderbuffer.call(this, t, r) }
  if (renderbufferStorage) gl.renderbufferStorage = function (t, fmt, w, h) {
    if (recording) { const r = getRec(this).rb; if (r) recRbFmt.set(r, ['R', fmt, 1]) }
    return renderbufferStorage.call(this, t, fmt, w, h)
  }
  if (renderbufferStorageMultisample) gl.renderbufferStorageMultisample = function (t, samp, fmt, w, h) {
    if (recording) { const r = getRec(this).rb; if (r) recRbFmt.set(r, ['R', fmt, samp]) }
    return renderbufferStorageMultisample.call(this, t, samp, fmt, w, h)
  }
  if (framebufferTexture2D) gl.framebufferTexture2D = function (t, att, tt, tex, lvl) {
    if (recording) { const f = getRec(this).fbo; if (f) { if (tex) f.att.set(att, recTexFmt.get(tex) ?? ['T', 0x8058, 1]); else f.att.delete(att) } }
    return framebufferTexture2D.call(this, t, att, tt, tex, lvl)
  }
  if (framebufferRenderbuffer) gl.framebufferRenderbuffer = function (t, att, rbt, rb) {
    if (recording) { const f = getRec(this).fbo; if (f) { if (rb) f.att.set(att, recRbFmt.get(rb) ?? ['R', 0x8058, 1]); else f.att.delete(att) } }
    return framebufferRenderbuffer.call(this, t, att, rbt, rb)
  }
  if (drawBuffers) gl.drawBuffers = function (bufs) {
    if (recording) { const f = getRec(this).fbo; if (f) f.bufs = Array.from(bufs) }
    return drawBuffers.call(this, bufs)
  }
  if (createVertexArray) gl.createVertexArray = function () { const v = createVertexArray.call(this); if (recording && v) recVaoObj.set(v, { en: 0, at: new Array(16).fill(null), div: new Uint16Array(16) }); return v }
  if (bindVertexArray) gl.bindVertexArray = function (v) { if (recording) { const s = getRec(this); s.vao = (v && recVaoObj.get(v)) || s.defVao } return bindVertexArray.call(this, v) }
  if (enableVertexAttribArray) gl.enableVertexAttribArray = function (i) { if (recording && i < 16) getRec(this).vao.en |= (1 << i); return enableVertexAttribArray.call(this, i) }
  if (disableVertexAttribArray) gl.disableVertexAttribArray = function (i) { if (recording && i < 16) getRec(this).vao.en &= ~(1 << i); return disableVertexAttribArray.call(this, i) }
  if (vertexAttribPointer) gl.vertexAttribPointer = function (i, sz, ty, norm, str, off) {
    if (recording && i < 16) getRec(this).vao.at[i] = [0, sz, ty, norm ? 1 : 0, str]
    return vertexAttribPointer.call(this, i, sz, ty, norm, str, off)
  }
  if (vertexAttribIPointer) gl.vertexAttribIPointer = function (i, sz, ty, str, off) {
    if (recording && i < 16) getRec(this).vao.at[i] = [1, sz, ty, 0, str]
    return vertexAttribIPointer.call(this, i, sz, ty, str, off)
  }
  if (vertexAttribDivisor) gl.vertexAttribDivisor = function (i, d) {
    if (recording && i < 16) getRec(this).vao.div[i] = d
    return vertexAttribDivisor.call(this, i, d)
  }
  if (enable) gl.enable = function (c) {
    if (recording) { const s = getRec(this); if (c === 3042) s.bOn = 1; else if (c === 2929) s.dOn = 1; else if (c === 2884) s.cOn = 1; else if (c === 2960) s.sOn = 1; else if (c === 35977) s.disc = 1 }
    return enable.call(this, c)
  }
  if (disable) gl.disable = function (c) {
    if (recording) { const s = getRec(this); if (c === 3042) s.bOn = 0; else if (c === 2929) s.dOn = 0; else if (c === 2884) s.cOn = 0; else if (c === 2960) s.sOn = 0; else if (c === 35977) s.disc = 0 }
    return disable.call(this, c)
  }
  if (blendFunc) gl.blendFunc = function (a, b) { if (recording) getRec(this).bF = [a, b, a, b]; return blendFunc.call(this, a, b) }
  if (blendFuncSeparate) gl.blendFuncSeparate = function (a, b, c, d) { if (recording) getRec(this).bF = [a, b, c, d]; return blendFuncSeparate.call(this, a, b, c, d) }
  if (blendEquation) gl.blendEquation = function (a) { if (recording) getRec(this).bE = [a, a]; return blendEquation.call(this, a) }
  if (blendEquationSeparate) gl.blendEquationSeparate = function (a, b) { if (recording) getRec(this).bE = [a, b]; return blendEquationSeparate.call(this, a, b) }
  if (depthFunc) gl.depthFunc = function (a) { if (recording) getRec(this).dF = a; return depthFunc.call(this, a) }
  if (depthMask) gl.depthMask = function (a) { if (recording) getRec(this).dM = a ? 1 : 0; return depthMask.call(this, a) }
  if (colorMask) gl.colorMask = function (r, g, b, a) { if (recording) getRec(this).cm = (r ? 1 : 0) | (g ? 2 : 0) | (b ? 4 : 0) | (a ? 8 : 0); return colorMask.call(this, r, g, b, a) }
  if (cullFace) gl.cullFace = function (a) { if (recording) getRec(this).cM = a; return cullFace.call(this, a) }
  if (drawArrays) gl.drawArrays = function (m, f, c) { if (recording) recordDraw(this, m, c); return drawArrays.call(this, m, f, c) }
  if (drawElements) gl.drawElements = function (m, c, t, o) { if (recording) recordDraw(this, m, c); return drawElements.call(this, m, c, t, o) }
  if (drawArraysInstanced) gl.drawArraysInstanced = function (m, f, c, ic) { if (recording) recordDraw(this, m, c && ic ? c : 0); return drawArraysInstanced.call(this, m, f, c, ic) }
  if (drawElementsInstanced) gl.drawElementsInstanced = function (m, c, t, o, ic) { if (recording) recordDraw(this, m, c && ic ? c : 0); return drawElementsInstanced.call(this, m, c, t, o, ic) }
  if (drawRangeElements) gl.drawRangeElements = function (m, st, en, c, t, o) { if (recording) recordDraw(this, m, c); return drawRangeElements.call(this, m, st, en, c, t, o) }

  // Whatever Godot asks of its own program it asks of the one that was made ahead.
  for (const name of ['getActiveAttrib', 'getActiveUniform', 'getActiveUniformBlockName', 'getActiveUniformBlockParameter', 'getActiveUniforms', 'getAttribLocation', 'getFragDataLocation',
    'getProgramParameter', 'getTransformFeedbackVarying', 'getUniform', 'getUniformBlockIndex', 'getUniformIndices', 'getUniformLocation', 'uniformBlockBinding', 'validateProgram']) {
    const was = gl[name]
    gl[name] = function (program, a, b) { return was.call(this, program?.ahead ?? program, a, b) }
  }
})()
