import { statistics, validate } from './report.js'
const el = (id) => document.getElementById(id)
const names = { godot: 'Godot Web', three: 'Three.js' }
const stamp = () => new Date().toISOString()
const reports = []
let course, pending, state, active
export const testing = () => !!state
const summary = (r) => r.stages.reduce((a, b) => (b.p95 > a.p95 ? b : a))
function display() {
  const list = el('history')
  list.replaceChildren()
  for (const r of reports) {
    const worst = summary(r)
    const article = document.createElement('article')
    const heading = document.createElement('h3')
    heading.textContent =
      (r.pass ? '#' + r.pass + '   ·   ' : '') +
      r.engine +
      '   ·   ' +
      r.height +
      'p   ·   ' +
      r.extras +
      ' walkers'
    const tag = document.createElement('span')
    tag.textContent =
      worst.p95 <= 1000 / 30 ? '30 FPS budget met' : 'Over 33.3 ms'
    tag.className = worst.p95 <= 1000 / 30 ? 'ok' : 'slow'
    heading.append(tag)
    const table = document.createElement('table')
    table.innerHTML =
      '<thead><tr><th>Route</th><th>FPS</th><th>p95 ms</th><th>p99 ms</th><th>&gt;50 ms</th></tr></thead>'
    for (const [i, row] of r.stages.entries()) {
      const tr = table.insertRow()
      for (const v of [
        course.stages[i].label,
        row.fps.toFixed(1),
        row.p95.toFixed(1),
        row.p99.toFixed(1),
        row.over50,
      ]) {
        const td = tr.insertCell()
        td.textContent = v
      }
    }
    article.append(heading, table)
    list.append(article)
  }
  el('save').disabled = !reports.length
}
async function load() {
  if (!course) {
    pending ??= fetch('./course.json').then((r) => {
      if (!r.ok) throw Error('Missing course')
      return r.json()
    })
    course = await pending
  }
  return course
}
function fit(h) {
  const element = document.querySelector('#' + active + ' .surface')
  if (!h) {
    element.removeAttribute('style')
    return
  }
  const w = (h * 16) / 9,
    rect = element.parentElement.getBoundingClientRect()
  const scale = Math.min(rect.width / w, rect.height / h)
  element.style.cssText =
    'width:' +
    w +
    'px;height:' +
    h +
    'px;top:50%;left:50%;transform:translate(-50%, -50%) scale(' +
    scale +
    ')'
}
function select() {
  state.ready = 0
  state.stage = 0
  const next = state.queue.shift()
  state.extras = next.extras
  state.height = next.height
  active = next.engine
  state.engine = {
    version: 2,
    engine: names[active],
    course: course.hash,
    at: stamp(),
    height: state.height,
    width: (state.height * 16) / 9,
    extras: state.extras,
    agent: navigator.userAgent,
    stages: [],
  }
  state.activate(active, true)
  fit(state.height)
  state.timeout = setTimeout(() => stop('Renderer startup timed out'), 120000)
}
function status(text) {
  el('status').textContent = text
}
export function stop(reason) {
  if (!state) return
  const old = state
  clearTimeout(old.timeout)
  state = null
  fit(0)
  active = null
  el('progress').hidden = true

  old.restore()
  status(
    reason ||
      'Complete. Save the reports or add a native result for comparison.',
  )
  display()
  if (!el('field').open) el('field').showModal()
}
export function pose(now) {
  if (!state) return null
  const age = state.ready ? (now - state.ready) / 1000 : 0
  const s = course.stages[state.stage]
  const t = Math.min(course.seconds, Math.max(0, age - course.warmup))
  const p =
    s.frames[Math.min(s.frames.length - 1, Math.floor(t * course.hz))].slice()
  if (s.id === 'crowd') {
    for (const [x, from, v, phase] of course.extras.slice(0, state.extras)) {
      const z = from + v * (t - course.seconds * 0.5)
      p.push(
        x,
        course.grade * z + 0.113,
        z,
        v < 0 ? Math.PI : 0,
        (phase + (t * Math.abs(v)) / 1.52) % 1,
      )
    }
  }
  const bar = el('progress')
  bar.querySelector('span').textContent =
    names[active] +
    ' · ' +
    state.height +
    'p' +
    '   /   ' +
    (state.stage + 1) +
    ' of 4   ·   ' +
    s.label +
    '   ·   ' +
    (!state.ready
      ? 'Loading'
      : age < course.warmup
        ? 'Warm-up'
        : Math.max(0, Math.ceil(course.seconds - t)) + ' s')
  bar.querySelector('i').style.width =
    (100 * (state.stage + Math.min(1, t / course.seconds))) / 4 + '%'
  return p
}
export function tick(engine, w, h, now) {
  const s = state
  if (!s || engine !== active) return
  if (w !== s.engine.width || h !== s.height) {
    if (s.ready) stop('Render resolution changed. Please retry.')
    return
  }
  if (!s.ready) {
    clearTimeout(s.timeout)
    s.ready = now
    s.last = null
    s.samples = []
    return
  }
  if (now - s.ready < course.warmup * 1000) return
  if (s.last !== null && now > s.last) s.samples.push(now - s.last)
  else if (s.last === null) {
    s.begin = now
    s.ready = now - course.warmup * 1000
  }
  s.last = now
  if (now - s.begin < course.seconds * 1000) return
  if (s.samples.length < 12) {
    stop(
      'Too few frames for a reliable pass. Check browser graphics acceleration and try 720p.',
    )
    return
  }
  s.engine.stages.push({
    id: course.stages[s.stage].id,
    ...statistics(s.samples),
    intervals: s.samples,
  })
  s.ready = 0
  if (++s.stage < course.stages.length) return
  reports.unshift(validate(s.engine, course))
  // Do not tear down the canvas in a renderer callback.
  s.stage = 0
  s.ready = 0
  active = engine
  queueMicrotask(() => {
    if (state !== s) return
    fit(0)
    if (s.queue.length) select()
    else stop()
  })
}
export function setup({ activate, restore, ready }) {
  el('suite').onclick = () => {
    if (state) return
    display()
    el('field').showModal()
    load().catch((e) => status(e.message))
  }
  el('order').onchange = () => {
    const fixed = el('order').value === 'sweep'
    el('height').disabled = el('density').disabled = fixed
    status(
      fixed
        ? 'Four passes, about four minutes. Both engines at 720p with 24 walkers, then 1080p with 48 walkers in reverse order.'
        : 'Choose a resolution and crowd size.',
    )
  }
  el('begin').onclick = async () => {
    if (!ready()) return status('Wait for the scene to load.')
    try {
      await load()
    } catch (e) {
      pending = null
      return status(e.message)
    }
    if (state || document.hidden || !el('field').open) return
    const height = +el('height').value
    const order = el('order').value
    const engines =
      order === 'both'
        ? ['three', 'godot']
        : order === 'reverse'
          ? ['godot', 'three']
          : [order]
    const pairs =
      order === 'sweep'
        ? [
            [720, 24, 'three'],
            [720, 24, 'godot'],
            [1080, 48, 'godot'],
            [1080, 48, 'three'],
          ]
        : engines.map((engine) => [height, +el('density').value, engine])
    state = {
      queue: pairs.map(([height, extras, engine]) => ({
        height,
        extras,
        engine,
      })),
      activate,
      restore,
    }
    el('field').close()
    el('progress').hidden = false
    select()
  }
  el('save').onclick = () => {
    const link = document.createElement('a')
    link.href = URL.createObjectURL(
      new Blob([JSON.stringify({ reports }, null, 2)], {
        type: 'application/json',
      }),
    )
    link.download = 'Wanderlust-' + Date.now() + '.json'
    link.click()
    setTimeout(() => URL.revokeObjectURL(link.href), 5000)
  }
  el('import').onchange = async (event) => {
    try {
      await load()
      const files = Array.from(event.target.files)
      const incoming = []
      for (const file of files) {
        if (file.size > 12000000) throw Error('Report is too large.')
        const data = JSON.parse(await file.text())
        for (const r of data.reports || [data])
          incoming.push(validate(r, course))
      }
      reports.unshift(...incoming)
      display()
      status(
        'Loaded ' +
          incoming.length +
          ' reports. Compare matching resolution and crowd sizes.',
      )
    } catch (e) {
      status('Import failed. ' + e.message)
    }
    event.target.value = ''
  }
}
