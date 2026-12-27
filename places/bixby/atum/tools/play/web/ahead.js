// Shaders made ahead. Godot makes each one when something is first drawn with it, and waits: in a browser that is half a minute without any movement at the start, and a second here and
// there on the road. This makes all of them while the files are still travelling, many at a time as KHR_parallel_shader_compile lets it, and hands each one over when Godot asks for it.
//
// Which ones, only a run of the game can tell. `atumAhead.list()` in the console gives the list of all that were made so far; laid beside the page as programs.json it is what the next visit
// makes ahead. A shader that is missing from the list, or has changed since, is made the old way and counted in `atumAhead.missed`. One that Godot wants before its turn is counted in `waited`
// when it was under way, and in `hurried` when it was not even begun. This goes before renderer.js, so that the list holds what the graphics card really gets.
//
// The game cannot begin without those that it needs at once: `atumAhead.ready` waits for them alone. The others are made while somebody plays. To tell them apart, call `atumAhead.seen()` in the
// run that makes the list, as soon as the first picture is there. The others follow in the order in which that run asked for them, so the last run that writes the list should be an ordinary
// drive from the beginning: Safari takes a tenth of a second for each one that comes too late, and the game stands still for that long.
//
// Each one that is ready takes a megabyte of memory, and a list for every hour and every screen has two thousand of which a drive uses six hundred. Chrome keeps what it has once made in a store of
// its own and makes it again from there in no time. So there all are made, but only the first and the next EXTRA are kept, and what nobody has asked for after a while is let go. Elsewhere all are kept.
// `atumAhead.again` counts those that were made from the store. To write a list, set `window.atumAheadRecord = true` before the page begins: otherwise its words are let go once all are made. A game that links one program twice needs it too.
(() => {
  const gl = WebGL2RenderingContext.prototype
  const { attachShader, compileShader, createProgram, createShader, deleteProgram, deleteShader, detachShader, getExtension, getProgramInfoLog, getProgramParameter, getShaderInfoLog, getShaderParameter, linkProgram, shaderSource, transformFeedbackVaryings } = gl
  const open = HTMLCanvasElement.prototype.getContext
  const TOGETHER = 24, LATER = 10, EXTRA = 240

  const lines = [], line = new Map(), shaders = [], known = new Map(), programs = [], listed = new Map(), asked = new Map(), early = new Set(), extensions = new Set(), order = new Set()
  let given = null, watching = true, recording = !!window.atumAheadRecord
  // What is ready, for the one picture (context) it was made in, what is being made and what waits for its turn. All are empty again if the graphics card forgets everything.
  const made = new Map(), under = [], waiting = []
  // The shaders that are on the list, and those of them that this graphics card would not have.
  const expected = new Set(), refused = new Set()
  let home = null, settle = null, drop = null
  const STORE = /Chrome\//.test(globalThis.navigator?.userAgent ?? ''), primed = new Set()
  let prune = null, kept = 0
  const told = window.atumAhead = { all: 0, done: 0, taken: 0, waited: 0, hurried: 0, missed: 0, again: 0, list, begin, seen: () => { watching = false; if (!recording && STORE && prune) setTimeout(prune, 22000) }, ready: Promise.resolve() }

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
  const nameIn = ([v, f, varyings, mode]) => named(shaders[v][2], shaders[f][2], varyings, mode)
  const nameOf = (program) => {
    const [vertex, fragment] = [35633, 35632].map((kind) => program.parts?.find((s) => s.kind === kind)?.key)
    return named(vertex, fragment, program.varyings, program.mode)
  }

  function list() {
    const rows = [...new Set([...programs.filter((row) => early.has(row)), ...order, ...programs, ...waiting])]
    return JSON.stringify({ context: given, extensions: [...extensions], first: early.size, lines, shaders, programs: rows })
  }

  // Everything on the list, in the picture that the game will draw into. Takes the list, answers when all is made.
  function begin(canvas, text) {
    let plan = JSON.parse(text)
    text = null
    recording = !!window.atumAheadRecord
    const on = open.call(canvas, 'webgl2', { ...plan.context, powerPreference: 'high-performance' })
    if (!on) return
    for (const name of plan.extensions) getExtension.call(on, name)
    const side = getExtension.call(on, 'KHR_parallel_shader_compile')
    for (const [i, one] of plan.lines.entries()) { lines.push(one); if (recording) line.set(one, i) }
    const first = Math.min(plan.first ?? plan.programs.length, plan.programs.length)
    const keys = new Array(plan.shaders.length), live = new Map(), uses = new Map()
    for (const [v, f] of plan.programs) for (const i of [v, f]) uses.set(i, (uses.get(i) ?? 0) + 1)
    for (const one of plan.shaders) shaders.push(one)
    for (const i of uses.keys()) if (shaders[i]?.[2]) expected.add(shaders[i][2])
    told.all = first
    if (recording) for (const row of plan.programs.slice(0, first)) early.add(row)
    given ??= plan.context
    waiting.push(...plan.programs)
    plan = null
    const shader = (i) => {
      if (live.has(i)) return live.get(i)
      const [kind, runs] = shaders[i], words = read(runs), it = createShader.call(on, kind)
      keys[i] = mark(words)
      shaderSource.call(on, it, words)
      compileShader.call(on, it)
      live.set(i, it)
      return it
    }
    let finish
    told.ready = new Promise((then) => { finish = then })
    home = on
    prune = () => {
      if (recording || home !== on) return
      for (const [key, all] of made) { primed.add(key); for (const p of all) deleteProgram.call(on, p) }
      made.clear()
      kept = Infinity
    }
    const releaseSource = () => {
      if (recording) return
      lines.length = 0; line.clear(); shaders.length = 0; known.clear(); programs.length = 0; listed.clear(); early.clear(); order.clear(); keys.length = 0
    }
    const forget = () => {
      home = null
      // What nobody makes any more stays on the list all the same.
      if (recording) for (const row of waiting) { programs.push(row); keep(nameIn(row), row) }
      made.clear(); expected.clear(); waiting.length = under.length = 0; uses.clear(); live.clear()
      releaseSource()
      finish()
    }
    canvas.addEventListener('webglcontextlost', forget)
    let ended = 0
    drop = (parts) => {
      told.done = Math.min(++ended, told.all)
      for (const p of parts) {
        const left = (uses.get(p) ?? 1) - 1
        uses.set(p, left)
        if (left <= 0 && live.has(p)) { deleteShader.call(on, live.get(p)); live.delete(p); uses.delete(p) }
      }
    }
    settle = ([program, key, parts]) => {
      // Detach shaders once linked so ANGLE/Metal can free shader ASTs and IR immediately when deleted.
      for (const p of parts) if (live.has(p)) detachShader.call(on, program, live.get(p))
      if (getProgramParameter.call(on, program, on.LINK_STATUS)) {
        if (recording || !STORE || ++kept <= told.all + EXTRA) made.set(key, [...(made.get(key) ?? []), program])
        else { deleteProgram.call(on, program); primed.add(key) }
      }
      else { deleteProgram.call(on, program); for (const p of parts) refused.add(keys[p]) }
      drop(parts)
    }
    // Whatever goes wrong here must not keep the game from beginning.
    const turn = () => { try { if (home === on) step() } catch (why) { console.warn('No more shaders ahead:', why); forget() } }
    const step = () => {
      if (on.isContextLost()) return forget()
      // The oldest first, and no more questions after the first that is not ready: in Safari each one waits for the graphics card.
      while (under.length && (!side || getProgramParameter.call(on, under[0][0], side.COMPLETION_STATUS_KHR))) {
        settle(under.shift())
        if (!side) break
      }
      const began = performance.now()
      while (waiting.length && under.length < (!side ? 1 : ended < told.all ? TOGETHER : LATER) && performance.now() - began < (ended < told.all ? 12 : 3)) {
        const row = waiting.shift(), [v, f, varyings, mode] = row
        const program = createProgram.call(on)
        attachShader.call(on, program, shader(v))
        attachShader.call(on, program, shader(f))
        if (recording) { known.set(keys[v], v); known.set(keys[f], f) }
        if (varyings) transformFeedbackVaryings.call(on, program, varyings, mode)
        linkProgram.call(on, program)
        const key = named(keys[v], keys[f], varyings, mode)
        if (recording) { programs.push(row); keep(key, row) }
        under.push([program, key, [v, f]])
      }
      if (ended >= told.all) finish()
      if (waiting.length || under.length) setTimeout(turn, ended < told.all ? 4 : 30)
      else releaseSource()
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
  const takeMade = (key) => {
    const list = made.get(key)
    if (!list?.length) return undefined
    const one = list.shift()
    if (!list.length) made.delete(key)
    return one
  }
  const hand = (key) => {
    const ready = takeMade(key)
    if (ready) return ready
    const at = under.findIndex((one) => one[1] === key)
    if (at >= 0) {
      told.waited++
      settle(under.splice(at, 1)[0])
      return takeMade(key)
    }
    const next = waiting.findIndex((row) => nameIn(row) === key)
    if (next >= 0) {
      told.hurried++
      const [row] = waiting.splice(next, 1)
      drop(row.slice(0, 2))
      if (recording) {
        for (const i of row.slice(0, 2)) known.set(shaders[i][2], i)
        programs.push(row)
        keep(key, row)
      }
    }
    else if (primed.has(key)) told.again++
    else if (told.all) told.missed++
  }
  gl.linkProgram = function (program) {
    // Linked a second time, it is another program.
    if (program.ahead) { deleteProgram.call(this, program.ahead); program.ahead = undefined }
    const key = nameOf(program), ahead = this === home ? hand(key) : undefined, parts = program.parts ?? []
    if (ahead) {
      told.taken++
      program.ahead = ahead
      // Godot's own two, never made, need not stay for a program that nobody uses. Godot links each only once.
      if (!recording) {
        for (const s of parts) detachShader.call(this, program, s)
        program.parts = undefined
      }
    }
    else {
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
      if (turn >= (listed.get(key)?.length ?? 0) && parts.length === 2) {
        const [v, f] = [35633, 35632].map((kind) => { const s = parts.find((one) => one.kind === kind); return note(kind, s.key, s.words) })
        const row = program.varyings ? [v, f, program.varyings, program.mode] : [v, f]
        programs.push(row)
        keep(key, row)
      }
      const row = listed.get(key)?.[turn]
      if (row) order.add(row)
      if (row && watching) early.add(row)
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
  // Whatever Godot asks of its own program it asks of the one that was made ahead.
  for (const name of ['getActiveAttrib', 'getActiveUniform', 'getActiveUniformBlockName', 'getActiveUniformBlockParameter', 'getActiveUniforms', 'getAttribLocation', 'getFragDataLocation', 
    'getProgramParameter', 'getTransformFeedbackVarying', 'getUniform', 'getUniformBlockIndex', 'getUniformIndices', 'getUniformLocation', 'uniformBlockBinding', 'useProgram', 'validateProgram']) {
    const was = gl[name]
    gl[name] = function (program, a, b) { return was.call(this, program?.ahead ?? program, a, b) }
  }
})()
