// What each kind of drawing costs in a page: atumProbe sorts every WebGL 2 draw of Godot's simple renderer by where it goes, and can leave one kind out while the game runs.
// For measuring only, never in a page that goes out. It has to be there before the engine makes its context: as the first script of the page, or through the browser's own tools
// (Page.addScriptToEvaluateOnNewDocument). Turn the browser's own pacing off (--disable-gpu-vsync --disable-frame-rate-limit), or a frame is always a whole number of screen refreshes.
//
//   await atumProbe.compare(['skin', 'sun', 'lamp', 'main'])   -> for each: milliseconds saved by leaving it out (median, least, most), n, and the draws and triangles of the last frame
//   await atumProbe.frame()                                    -> one frame as a list: [kind, size drawn into, program, triangles, copies]
//   atumProbe.without = 'sun'                                  -> leave a kind out until it is set to ''
//
// Kinds: shape (blend shapes), skin (bones, and shapes too when left out), sun (depth only, 1024 or larger), lamp (depth only, smaller), main (the 3D picture), glow (smaller pictures), post (whole screen), ui.
// It goes by size and by the depth test, since WebGL has no names. A lamp whose part of the shadow atlas is 1024 or larger counts as sun: set the atlas smaller to tell them apart. At a 3D scale of 1 a material
// without a depth test counts as post or ui.
// WHILE A KIND IS LEFT OUT THE PICTURE IS WRONG: people stand still with hair and hats beside their heads, or the screen is white. Tell whoever is watching.
// What it says is the most that removing a kind could save, the browser's own work for each draw included. Only the slowest stage of a frame shows. Without any draws at all Chrome idles at a timer, so that is no measurement.
(() => {
  const proto = WebGL2RenderingContext.prototype, own = {}
  const P = window.atumProbe = { without: '', last: {} }
  const ofProgram = new WeakMap(), depthOnly = new WeakMap(), numbers = new WeakMap()
  let gl = null, target = null, size = [0, 0], program = null, turning = false, deep = false, counts = {}, sizes = {}, main = '', frames = 0, list = null, want = null, times = null, before = 0, numbered = 0
  for (const name of ['viewport', 'bindFramebuffer', 'enable', 'disable', 'useProgram', 'attachShader', 'beginTransformFeedback', 'endTransformFeedback', 'drawElements', 'drawArrays', 'drawElementsInstanced', 'drawArraysInstanced']) own[name] = proto[name]
  const number = (thing) => { if (!thing) return 0; if (!numbers.has(thing)) numbers.set(thing, ++numbered); return numbers.get(thing) }
  const wrap = (name, first) => { proto[name] = function (...all) { if ((gl ??= this) === this) first.call(this, ...all); return own[name].apply(this, all) } }
  wrap('beginTransformFeedback', () => { turning = true })
  wrap('endTransformFeedback', () => { turning = false })
  wrap('enable', function (what) { if (what === this.DEPTH_TEST) deep = true })
  wrap('disable', function (what) { if (what === this.DEPTH_TEST) deep = false })
  wrap('useProgram', (p) => { program = p })
  wrap('bindFramebuffer', function (to, buffer) { if (to !== this.READ_FRAMEBUFFER) target = buffer })
  wrap('viewport', function (x, y, w, h) { size = [w, h] })
  wrap('attachShader', function (p, shader) { if (this.getShaderSource(shader)?.includes('#define USE_BLEND_SHAPES')) ofProgram.set(p, 'shape') })

  const kind = (copies) => {
    if (turning) return ofProgram.get(program) ?? 'skin'
    const [w, h] = size
    if (target) {
      if (!depthOnly.has(target)) depthOnly.set(target, gl.getFramebufferAttachmentParameter(gl.DRAW_FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE) === gl.NONE)
      if (depthOnly.get(target)) return Math.max(w, h) >= 1024 ? 'sun' : 'lamp'
      const at = `${w}x${h}`
      if (deep) sizes[at] = (sizes[at] ?? 0) + 1
      if (w !== gl.canvas.width || h !== gl.canvas.height) return at === main ? 'main' : 'glow'
    }
    // At full size the 3D picture, copies of the screen and the interface go into the same buffer. Only the first asks what stands in front. A copy is a plain triangle, and the interface is drawn by the instance.
    return deep ? 'main' : copies ? 'ui' : 'post'
  }
  const left = (k) => P.without && (k === P.without || (P.without === 'skin' && k === 'shape'))
  const draw = (name, count, copies) => {
    proto[name] = function (...all) {
      if (gl && this !== gl) return own[name].apply(this, all)
      const mode = all[0], n = all[count], many = copies ? all[copies] : 0, k = kind(many)
      const triangles = (mode === this.TRIANGLES ? Math.floor(n / 3) : mode === this.TRIANGLE_STRIP || mode === this.TRIANGLE_FAN ? Math.max(0, n - 2) : 0) * Math.max(1, many)
      const c = counts[k] ??= { draws: 0, triangles: 0 }
      c.draws++
      c.triangles += triangles
      list?.push([k, size.join('x'), number(program), triangles, many])
      if (!left(k)) return own[name].apply(this, all)
    }
  }
  draw('drawElements', 1, 0)
  draw('drawArrays', 2, 0)
  draw('drawElementsInstanced', 1, 4)
  draw('drawArraysInstanced', 2, 3)

  const next = window.requestAnimationFrame.bind(window)
  window.requestAnimationFrame = (then) => next((now) => {
    counts = {}
    if (want) list = []
    try { return then(now) } finally {
      // Other scripts ask for frames too. Only one that drew counts.
      if (Object.keys(counts).length) {
        P.last = counts
        if (times && before) times.push(now - before)
        before = now
        // The 3D picture is the size that most is drawn into.
        if (++frames % 30 === 0 || !main) { main = Object.entries(sizes).sort((a, b) => b[1] - a[1])[0]?.[0] ?? main; sizes = {} }
        if (list?.length) { const give = want; want = null; give(list); list = null }
      }
    }
  })
  P.frame = () => new Promise((then) => { want = then })
  const middle = (all) => { const s = [...all].sort((a, b) => a - b), m = s.length >> 1; return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2 }
  const sample = async (without, seconds) => {
    P.without = without
    await new Promise((then) => setTimeout(then, 400))
    times = []
    before = 0
    await new Promise((then) => setTimeout(then, seconds * 1000))
    const all = times
    times = null
    P.without = ''
    if (!all.length) throw new Error('No frame was drawn. Is the page in front, and the game running?')
    return all.reduce((a, b) => a + b, 0) / all.length
  }
  // An untouched sample stands between every two others, and each is held against its own neighbours: a game changes while one measures, and so does a shared computer.
  P.compare = async (kinds, { seconds = 2.5, rounds = 5 } = {}) => {
    const saved = Object.fromEntries(kinds.map((k) => [k, []])), plain = [await sample('', seconds)]
    const drawn = structuredClone(P.last)
    for (let round = 0; round < rounds; round++) {
      for (const k of round % 2 ? [...kinds].reverse() : kinds) {
        const off = await sample(k, seconds)
        plain.push(await sample('', seconds))
        saved[k].push((plain.at(-1) + plain.at(-2)) / 2 - off)
      }
    }
    const sum = (all) => ({ median: +middle(all).toFixed(2), least: +Math.min(...all).toFixed(2), most: +Math.max(...all).toFixed(2), n: all.length })
    return { frame: sum(plain), saves: Object.fromEntries(kinds.map((k) => [k, { ...sum(saved[k]), ...drawn[k] }])) }
  }
})()
