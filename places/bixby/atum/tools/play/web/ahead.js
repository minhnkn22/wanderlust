// Shaders made ahead, by screen density and by occasion. Godot makes each one when something is first drawn with it, and waits: in a browser that is half a minute without any
// movement at the start, and several seconds when dusk, night, rain or walking first arrives. This makes only the shaders for the screen density in use, and only for what is needed
// now: the first picture and the morning drive at startup, and later occasions (dusk, night, rain, behind, on foot) when the game says they are coming (`atumAhead.soon(name)`),
// many at a time as KHR_parallel_shader_compile lets it. Unclaimed programs from an occasion that is over (`atumAhead.over(name)`) are let go so memory stays flat.
//
// Recording: set `window.atumAheadRecord = true` before the page begins, call `atumAhead.seen()` when the first picture is there, and `atumAhead.at(name)` whenever the occasion
// changes (e.g. 'drive', 'dusk', 'night', 'rain', 'behind', 'foot'). Save `atumAhead.list()` as programs.json. Record once on an ordinary screen (1x) and once on a dense screen
// (2x), ending with an ordinary drive from the beginning so early and drive rows sit in drive order.
//
// In play:
//   atumAhead.at(names)           current occasion(s) while recording (default 'drive' after seen())
//   atumAhead.soon(names, urgent) compile standby programs for occasion(s); resolves when the work finishes or is cancelled
//   atumAhead.over(names)         end occasion(s) and delete unclaimed programs belonging only to ended occasions
//   atumAhead.pending(names)      how many standby/in-flight programs for occasion(s) are not ready yet
//   atumAhead.readyFor(names)     true when pending(names) === 0
(() => {
  const gl = WebGL2RenderingContext.prototype
  const { attachShader, compileShader, createProgram, createShader, deleteProgram, deleteShader, detachShader, getExtension, getProgramInfoLog, getProgramParameter, getShaderInfoLog, getShaderParameter, linkProgram, shaderSource, transformFeedbackVaryings, useProgram } = gl
  const open = HTMLCanvasElement.prototype.getContext
  const TOGETHER = 32, LATER = 10
  // Bit 1 = ordinary screen (dpr <= 1), bit 2 = dense / Retina screen (dpr > 1, renderer.js uses HDR).
  const BIT = (globalThis.devicePixelRatio ?? 1) > 1 ? 2 : 1

  const lines = [], line = new Map(), shaders = [], known = new Map(), programs = [], listed = new Map(), asked = new Map(), extensions = new Set(), order = new Set()
  const occasions = ['early', 'drive'], occIndex = new Map([['early', 0], ['drive', 1]])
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
  // Shader hashes expected to be handed from ahead (skip duplicate compile in gl.compileShader), and refused by this GPU.
  const expected = new Set(), refused = new Set()
  let home = null, settle = null, drop = null, enqueue = null, kick = null, releaseSource = null
  let activeMask = 3, urgentMask = 0, scheduled = false
  const meta = new WeakMap() // row -> { queued, ready, taken }
  const stateOf = (row) => { let s = meta.get(row); if (!s) { s = { queued: false, ready: false, taken: false }; meta.set(row, s) } return s }

  const pendingMask = (mask) => {
    if (!mask || recording || !home) return 0
    let n = 0
    for (const row of standby) {
      if ((row[3] & mask) === 0) continue
      const st = stateOf(row)
      if (!st.taken && !st.ready) n++
    }
    return n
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
    for (const [key, arr] of made) {
      for (let i = arr.length - 1; i >= 0; i--) {
        const [program, row] = arr[i]
        if ((row[3] & activeMask) === 0) {
          deleteProgram.call(home, program)
          const st = stateOf(row)
          st.queued = false
          st.ready = false
          arr.splice(i, 1)
        }
      }
      if (!arr.length) made.delete(key)
    }
    checkWaiters()
  }
  function pending(names) { return pendingMask(occMask(names, false)) }
  function readyFor(names) { return pending(names) === 0 }

  const told = window.atumAhead = {
    all: 0, done: 0, taken: 0, waited: 0, hurried: 0, missed: 0, again: 0,
    list, begin, at, soon, over, pending, readyFor,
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
    return JSON.stringify({ version: 2, context: given, extensions: [...extensions], first: earlyCount, occasions, lines, shaders, programs: clean })
  }

  // Load the list for the active screen density and queue its early + drive programs. Other occasions stay compact in `standby` until soon() asks for them.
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
    // If a caller/test explicitly capped plan.first below the recorded early count, demote later early rows to drive.
    if (isV2 && plan.first !== undefined) {
      for (let i = planFirst; i < normalized.length; i++) {
        if ((normalized[i][3] & 1) !== 0) normalized[i][3] = (normalized[i][3] & ~1) | 2
      }
    }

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
      // Only rows that belong to a named occasion (bits >= 2) need to stay in standby after startup.
      for (const row of keepRows) if ((row[3] & ~3) !== 0) standby.push(row)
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

    const initialRows = recording
      ? normalized.filter((r) => (r[2] & BIT) !== 0)
      : normalized.filter((r) => (r[2] & BIT) !== 0 && (r[3] & 3) !== 0)
    const earlyRows = initialRows.filter((r) => (r[3] & 1) !== 0)
    const driveRows = initialRows.filter((r) => (r[3] & 1) === 0)
    told.all = earlyRows.length
    for (const row of earlyRows) enqueue(row, false)
    for (const row of driveRows) enqueue(row, false)

    const shader = (i) => {
      if (live.has(i)) return live.get(i)
      const [kind, runs, key] = shaders[i], words = read(runs), it = createShader.call(on, kind)
      keys[i] = key ?? mark(words)
      shaderSource.call(on, it, words)
      compileShader.call(on, it)
      live.set(i, it)
      return it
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
      if (!on.isContextLost()) {
        for (const entries of made.values()) for (const [program] of entries) deleteProgram.call(on, program)
        for (const [program] of under) deleteProgram.call(on, program)
        for (const shader of live.values()) deleteShader.call(on, shader)
      }
      made.clear(); expected.clear(); waiting.length = under.length = 0; uses.clear(); live.clear()
      while (waiters.length) waiters.pop()[1]()
      releaseSource()
      finish()
    }
    canvas.addEventListener('webglcontextlost', forget)

    let ended = 0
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
        } else {
          st.ready = true
          made.set(key, [...(made.get(key) ?? []), [program, row]])
        }
      } else {
        deleteProgram.call(on, program)
        st.queued = false
        st.ready = false
        // No more work for this row. Let Godot compile it and report the failure in the usual way.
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
      if (!scheduled && home === on && (waiting.length || under.length)) {
        scheduled = true
        const fast = ended < told.all || urgentMask !== 0
        setTimeout(turn, fast ? 4 : 30)
      }
    }
    const step = () => {
      if (on.isContextLost()) return forget()
      // With parallel compile, poll every in-flight program (non-blocking) so a slow shader never stalls ready ones behind it.
      // Without it (Safari), settle only one oldest program per tick so each frame stays responsive.
      if (side) {
        for (let i = 0; i < under.length; ) {
          if (getProgramParameter.call(on, under[i][0], side.COMPLETION_STATUS_KHR)) settle(under.splice(i, 1)[0])
          // An optional warm-up must never hold engine.start() forever on a stalled driver.
          else if (performance.now() - under[i][4] > 60000) return forget()
          else i++
        }
      } else if (under.length) {
        settle(under.shift())
      }
      const isUrgent = urgentMask !== 0 && (waiting.some((r) => (r[3] & urgentMask) !== 0) || under.some((u) => (u[3][3] & urgentMask) !== 0))
      if (!isUrgent) urgentMask = 0
      const fast = ended < told.all || watching || isUrgent
      const limit = !side ? 1 : fast ? TOGETHER : LATER
      const slice = (ended < told.all || watching) ? 12 : isUrgent ? 14 : 3
      const began = performance.now()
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
      }
      checkWaiters()
      if (ended >= told.all) finish()
      if (waiting.length || under.length) {
        scheduled = true
        setTimeout(turn, fast ? 4 : 30)
      } else if (!recording) {
        compactSource()
      }
    }
    turn()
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
    // After the last turn there may never be another occasion to compact the list.
    if (!recording && !waiting.length && !under.length && standby.length && standby.every((r) => stateOf(r).taken)) releaseSource()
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
    if (recording && program?._row) {
      program._row[2] |= BIT
      if (watching) program._row[3] = 1
      else if ((program._row[3] & 1) === 0) program._row[3] |= where
    }
    return useProgram.call(this, program?.ahead ?? program)
  }
  // Whatever Godot asks of its own program it asks of the one that was made ahead.
  for (const name of ['getActiveAttrib', 'getActiveUniform', 'getActiveUniformBlockName', 'getActiveUniformBlockParameter', 'getActiveUniforms', 'getAttribLocation', 'getFragDataLocation',
    'getProgramParameter', 'getTransformFeedbackVarying', 'getUniform', 'getUniformBlockIndex', 'getUniformIndices', 'getUniformLocation', 'uniformBlockBinding', 'validateProgram']) {
    const was = gl[name]
    gl[name] = function (program, a, b) { return was.call(this, program?.ahead ?? program, a, b) }
  }
})()
