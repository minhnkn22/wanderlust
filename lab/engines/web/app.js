import * as suite from './suite.js'
import { createMotion } from './motion.js'
const $ = (s) => document.querySelector(s)
const engines = ['three', 'godot'],
  keys = new Set(),
  init = performance.now()
const data = { three: {}, godot: {} },
  dialog = $('dialog')
const query = new URLSearchParams(location.search)
let mode,
  view = 0,
  light = 0,
  motion,
  three,
  notice,
  sequence = null,
  epoch = 0,
  prev = 0,
  sizes
import { lights } from '../lighting.mjs'
window.lights = lights
function message(text, delay = 2300) {
  clearTimeout(notice)
  $('#notice').textContent = text
  $('#notice').hidden = !text
  if (delay) notice = setTimeout(() => ($('#notice').hidden = true), delay)
}
window.fail = (e, error) => {
  const el = $('#' + e + ' .load')
  el.classList.add('error')
  el.hidden = false
  el.textContent = String(error)
  $('#' + e + ' output').textContent = 'Unavailable'
  data[e].error = true
  if (sequence) finish('Test interrupted')
  suite.stop('Test interrupted. ' + error)
}
window.tick = (e, w, h) => {
  const a = data[e],
    now = performance.now()
  if (!a.first) {
    a.first = now
    a.ready = (now - a.start) / 1000
    $('#' + e + ' .load').hidden = true
  }
  if (a.last && now > a.last) {
    const dt = now - a.last
    a.samples.push(dt)
    if (a.samples.length > 75) a.samples.shift()
    if (sequence && sequence.start && e === mode && a.last >= sequence.start)
      sequence.frames.push(dt)
  }
  suite.tick(e, w, h, now)
  a.last = now
  a.pixels = w + ' × ' + h
  if (!a.shown || now - a.shown > 400) {
    const fps = (1000 * a.samples.length) / a.samples.reduce((a, b) => a + b, 0)
    $('#' + e + ' output').textContent = Number.isFinite(fps)
      ? fps.toFixed(fps < 10 ? 1 : 0) + ' FPS'
      : 'Ready'
    a.shown = now
  }
}
async function activate(next, force = false) {
  mode = next
  const id = ++epoch
  for (const b of document.querySelectorAll('[data-mode]'))
    b.setAttribute('aria-pressed', b.dataset.mode === mode)
  for (const e of engines) {
    const el = $('#' + e),
      surface = el.querySelector('.surface')
    el.hidden = mode !== 'both' && mode !== e
    if (el.hidden || force) {
      if (e === 'three') {
        three?.dispose()
        three = null
      }
      surface.replaceChildren()
    }
    if (el.hidden || surface.childElementCount) continue
    const a = data[e]
    Object.assign(a, {
      start: id === 1 ? init : performance.now(),
      last: 0,
      first: 0,
      shown: 0,
      error: false,
      samples: [],
    })
    el.querySelector('.load').hidden = false
    el.querySelector('output').textContent = 'Loading'
    if (e === 'godot') {
      const f = document.createElement('iframe')
      f.src = './godot.html'
      f.tabIndex = -1
      f.title = 'Godot canvas'
      surface.append(f)
    } else {
      const canvas = document.createElement('canvas')
      surface.append(canvas)
      Promise.all([import('./three.js'), assets])
        .then(async ([lib]) => {
          if (!canvas.isConnected || !window.assetsReady) return
          const instance = await lib.mount(canvas)
          if (canvas.isConnected) three = instance
          else instance.dispose()
        })
        .catch((error) => window.fail(e, error))
    }
  }
}
function markView(index) {
  for (const b of document.querySelectorAll('[data-view]'))
    b.setAttribute('aria-pressed', +b.dataset.view === index)
}
function select(index) {
  view = index
  motion?.start(view)
  markView(view)
  message('')
}
function lighting() {
  light = (light + 1) % window.lights.length
  $('#light span').textContent = window.lights[light].name
}
function show() {
  const mb = (n) => (n / 1e6).toFixed(2) + ' MB'
  $('#results').innerHTML = engines
    .map((e) => {
      const a = data[e],
        b = a.result
      return (
        '<tr><td>' +
        (e === 'three' ? 'Three.js' : 'Godot') +
        '</td><td>' +
        (sizes ? mb(sizes[e]) : '…') +
        '</td><td>' +
        (b?.ready || a.ready ? (b?.ready || a.ready).toFixed(2) + ' s' : '—') +
        '</td><td>' +
        (b ? b.fps.toFixed(1) : '—') +
        '</td><td>' +
        (b ? b.p95.toFixed(1) + ' ms' : '—') +
        '</td></tr>'
      )
    })
    .join('')
  $('#size').textContent = sizes
    ? 'Shared scene ' +
      mb(sizes.scene) +
      ' · ' +
      (data.godot.result?.pixels ||
        data.three.pixels ||
        data.godot.pixels ||
        '')
    : 'Loading sizes'
  dialog.showModal()
}
function finish(reason) {
  const s = sequence
  sequence = null
  activate(s.mode)
  message(reason)
  if (!reason) show()
}
function sample(now, p) {
  const a = data[mode],
    s = sequence
  if (now - a.start > 90000 && !a.first) return finish('Startup timeout')
  if (!a.first || now - a.first < 1800) {
    message(
      'Warming up ' +
        (mode === 'three' ? 'Three.js' : 'Godot') +
        ' · Esc to cancel',
      0,
    )
    return
  }
  if (!s.start) s.start = now
  const t = (now - s.start) / 1000
  // Same smooth camera pass down the grade for each renderer.
  const z = 22 - (44 * t) / 15
  p.splice(0, 7, -12.6, 3.3 + z * motion.grade, z, 0, 4.15, z * 0.48, 63)
  // Keep the curb lane clear and animate both rigs during measurement.
  const pedestrian = 9 - 1.2 * t,
    vehicle = 28 - t * 3.8
  p.splice(7, 3, -7.5, motion.grade * vehicle - 0.018, vehicle)
  p.splice(
    14,
    6,
    -1.7,
    motion.ground(-1.7, pedestrian),
    pedestrian,
    Math.PI,
    1,
    ((t * 1.2) / 1.52) % 1,
  )
  message(
    (mode === 'three' ? '1 / 2   Three.js' : '2 / 2   Godot') +
      '   ·   ' +
      Math.max(0, Math.ceil(15 - t)) +
      's   ·   Esc to cancel',
    0,
  )
  if (t < 15) return
  const f = s.frames.sort((x, y) => x - y)
  if (f.length < 2) return finish('Too few frames')
  a.result = {
    ready: a.ready,
    pixels: a.pixels,
    fps: (1000 * f.length) / f.reduce((x, y) => x + y),
    p95: f[Math.ceil(f.length * 0.95) - 1],
  }
  if (mode === 'three') {
    s.start = 0
    s.frames = []
    activate('godot')
  } else if (a.result.pixels !== data.three.result.pixels) {
    delete a.result
    delete data.three.result
    finish('Unequal resolutions · resize and try again')
  } else finish()
}
function animate(now) {
  requestAnimationFrame(animate)
  if (!motion) return
  let remaining = Math.min(0.2, (now - prev) / 1000)
  prev = now
  if (!sequence && !suite.testing() && !document.querySelector('dialog[open]'))
    while (remaining > 0) {
      const dt = Math.min(remaining, 1 / 90)
      const hint = motion.tick(dt, keys)
      if (hint) message(hint, 1000)
      remaining -= dt
    }
  if (motion.player.view !== view) {
    view = motion.player.view
    markView(view)
  }
  const p = suite.pose(now) ?? motion.frame(light)
  if (sequence) sample(now, p)
  window.frameData = p.join(',')
  three?.render(p)
  $('#activity').textContent =
    sequence || suite.testing()
      ? 'Test in progress'
      : motion.player.drive
        ? Math.round(Math.abs(motion.car.speed) * 2.237) + ' mph · Model Y'
        : motion.nearby()
          ? 'F · Enter Model Y'
          : mode === 'both'
            ? 'Linked cameras'
            : 'Single renderer'
}
const assets = Promise.all(
  ['street', 'vehicle', 'walker', 'guest', 'local', 'layout'].map(async (k) => {
    const zipped = k !== 'layout' && window.DecompressionStream
    const res = await fetch(
      './' + k + (k === 'layout' ? '.json' : zipped ? '.glb.bin' : '.glb'),
    )
    if (!res.ok) throw Error(k + ' unavailable')
    if (k === 'layout') {
      const layout = await res.json()
      motion = createMotion(layout)
      motion.grade = layout.grade
      motion.start(view)
      window.frameData = motion.frame(light).join(',')
    } else
      window[k + 'Bytes'] = new Uint8Array(
        await (
          zipped
            ? new Response(
                res.body.pipeThrough(new DecompressionStream('gzip')),
              )
            : res
        ).arrayBuffer(),
      )
  }),
)
  .then(() => {
    window.assetsReady = true
    $('#begin').disabled = false
    $('#begin').textContent = 'Start test'
  })
  .catch((error) => {
    $('#status').textContent =
      'Could not load the scene. Reload this page to retry.'
    for (const e of engines) window.fail(e, error)
  })
fetch('./sizes.json')
  .then((r) => r.json())
  .then((s) => (sizes = s))
document.addEventListener('keydown', (e) => {
  const k = e.code
  if (suite.testing()) {
    if (k === 'Escape') {
      e.preventDefault()
      suite.stop('Canceled.')
    }
    return
  }
  if ($('#field').open) return
  if (sequence) {
    if (k === 'Escape') finish('Test canceled')
    return
  }
  if (dialog.open || e.ctrlKey || e.metaKey || e.altKey) return
  if (k.startsWith('Arrow') || k === 'Space') e.preventDefault()
  keys.add(k)
  if (e.repeat) return
  if (/^Digit[1-5]$/.test(k)) select(+k.at(-1) - 1)
  if (k === 'KeyR') select(view)
  if (k === 'KeyL') lighting()
  if (k === 'KeyF' && motion) {
    const text = motion.board()
    if (text) message(text)
    else {
      view = motion.player.view
      markView(view)
    }
  }
})
window.addEventListener('keyup', (e) => keys.delete(e.code))
window.addEventListener('blur', () => keys.clear())
for (const type of ['resize', 'visibilitychange'])
  window.addEventListener(type, () => {
    suite.stop('Test stopped. Keep the tab visible and the window unchanged.')
    if (sequence) finish('Test stopped · keep the window visible and unchanged')
  })
$('main').onpointerdown = (e) => {
  e.currentTarget.setPointerCapture(e.pointerId)
  document.activeElement?.blur()
}
$('main').onpointermove = (e) => {
  if (
    !suite.testing() &&
    !sequence &&
    e.currentTarget.hasPointerCapture(e.pointerId)
  )
    motion?.look(-e.movementX * 0.004, -e.movementY * 0.004)
}
document.addEventListener('click', (e) => {
  const b = e.target.closest('button')
  if (!b || b.closest('#field')) return
  if (suite.testing()) {
    suite.stop('Canceled.')
    return
  }
  if (sequence) {
    finish('Test canceled')
    return
  }
  if (b.dataset.mode) activate(b.dataset.mode)
  if (b.dataset.view) select(+b.dataset.view)
  if (b.id === 'light') lighting()
  if (b.id === 'reset') select(view)
  if (b.id === 'report') {
    keys.clear()
    show()
  }
  if (b.id === 'full')
    (document.fullscreenElement
      ? document.exitFullscreen()
      : document.documentElement.requestFullscreen()
    ).catch(() => message('Use the browser fullscreen shortcut'))
  if (b.id === 'run') {
    dialog.close()
    keys.clear()
    if (!window.assetsReady) return message('Wait for the scene to load')
    select(0)
    sequence = { mode, start: 0, frames: [] }
    for (const e of engines) delete data[e].result
    activate('three', true)
  }
})
select(Math.max(0, Math.min(4, (parseInt(query.get('view')) || 1) - 1)))
activate(engines.includes(query.get('engine')) ? query.get('engine') : 'both')
requestAnimationFrame(animate)

let previousMode
suite.setup({
  ready: () => window.assetsReady,
  activate: (name, force) => {
    previousMode ??= mode
    keys.clear()
    activate(name, force)
  },
  restore: () => {
    window.frameData = motion.frame(light).join(',')
    activate(previousMode, true)
    previousMode = null
  },
})
if (query.has('lab')) $('#suite').click()
