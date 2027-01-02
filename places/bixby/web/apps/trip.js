// The whole coast as one line: the stops, the car, and what comes next.
import { clamp, h, icon, mark, press, put } from '../ui.js'
import { say } from '../words.js'

const SVG = 'http://www.w3.org/2000/svg'
const draw = (tag, props) => {
  const node = document.createElementNS(SVG, tag)
  for (const [key, value] of Object.entries(props)) node.setAttribute(key, value)
  return node
}
const MILE = 1609.344

export const far = (metres) => {
  const miles = metres / MILE
  return miles < 0.1 ? Math.max(0, Math.round((metres * 3.28084) / 50) * 50) + ' ft' : (miles < 10 ? miles.toFixed(1) : Math.round(miles)) + ' ' + say('trip.unit')
}

export function trip(pane, layer) {
  let route, car, driven, line
  let chosen = null
  let drawn = ''
  const pins = new Map()
  const rows = new Map()

  const map = h('div', { class: 'wl-map' })
  const next = h('div', { class: 'wl-next' }, h('small', { text: say('trip.next') }), h('b'), h('span'))
  const count = h('span', { class: 'wl-quiet' })
  const stops = h('ol', { class: 'wl-stops wl-scroll' })
  pane.append(map, h('div', { class: 'wl-plan' }, next, stops, count))

  const at = (lat, lon) => [(lon - route.west) * route.k, (route.north - lat) * 100]

  async function chart() {
    route = await layer.route()
    if (!route) return
    const all = route.route.map(([lon, lat]) => at(lat, lon))
    const xs = all.map((p) => p[0])
    const ys = all.map((p) => p[1])
    const box = [Math.min(...xs) - 30, Math.min(...ys) - 34, Math.max(...xs) + 34, Math.max(...ys) + 40]
    const svg = draw('svg', { viewBox: `${box[0]} ${box[1]} ${box[2] - box[0]} ${box[3] - box[1]}`, preserveAspectRatio: 'xMidYMid slice', role: 'img', 'aria-label': say('trip.line') })
    const road = 'M' + all.map((p) => p.map((n) => n.toFixed(1)).join(' ')).join('L')
    svg.append(draw('path', { d: route.land, class: 'wl-land' }), draw('path', { d: road, class: 'wl-road-edge' }), draw('path', { d: road, class: 'wl-road' }))
    driven = draw('path', { d: '', class: 'wl-driven' })
    svg.append(driven)
    for (const [id, [lat, lon]] of Object.entries(route.stops)) {
      const [x, y] = at(lat, lon)
      const pin = draw('circle', { cx: x, cy: y, r: 5, class: 'wl-pin', 'data-stop': id })
      pin.addEventListener('click', () => choose(id, true))
      pins.set(id, pin)
      svg.append(pin)
    }
    car = draw('g', { class: 'wl-me' })
    car.append(draw('circle', { r: 15, class: 'wl-me-glow' }), draw('circle', { r: 7 }))
    svg.append(car)
    line = all
    map.replaceChildren(svg)
    drawn = ''
    tick(layer.now)
  }

  function choose(id, seen) {
    chosen = chosen === id && !seen ? null : id
    for (const [key, row] of rows) {
      row.item.classList.toggle('wl-chosen', key === chosen)
      mark(row.head, 'aria-expanded', key === chosen)
    }
    for (const [key, pin] of pins) pin.classList.toggle('wl-chosen', key === chosen)
    if (seen) rows.get(id)?.item.scrollIntoView({ block: 'nearest' })
  }

  function list(trip) {
    rows.clear()
    stops.replaceChildren(
      ...trip.map(({ id, name }) => {
        const state = h('small')
        const head = h('button', { class: 'wl-stop-head', 'aria-expanded': 'false', onclick: () => choose(id) }, h('i', { class: 'wl-dot' }, icon('check')), h('span', { text: name }), state)
        const photo = h('button', { class: 'wl-stop-photo', hidden: true, 'aria-label': name, onclick: () => layer.guide.openStop(id) })
        const track = press('pin', say('way.track'), () => layer.send('track:' + id))
        const start = press('car', say('trip.start'), () => layer.send('start_at:' + id))
        const real = press('guide', say('hud.tabs.guide'), () => layer.guide.openStop(id))
        const item = h('li', { 'data-stop': id }, head, h('div', { class: 'wl-stop-more' }, photo, track, start, real))
        rows.set(id, { item, head, state, photo, track, start, real })
        return item
      }),
    )
    const now = trip.find((stop) => stop.tracked) ?? trip.find((stop) => !stop.stamped)
    if (now) choose(now.id, true)
  }

  function place(s) {
    if (!line || typeof s.lat !== 'number' || typeof s.lon !== 'number') return
    const [x, y] = at(s.lat, s.lon)
    const spot = `${x.toFixed(1)} ${y.toFixed(1)}`
    if (spot === drawn) return
    drawn = spot
    car.setAttribute('transform', `translate(${spot})`)
    // The road behind the car, up to the point of it that is nearest.
    let best = Infinity
    let cut = 0
    let end = [x, y]
    for (let i = 1; i < line.length; i++) {
      const [ax, ay] = line[i - 1]
      const dx = line[i][0] - ax
      const dy = line[i][1] - ay
      const share = clamp(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy || 1), 0, 1)
      const miss = Math.hypot(ax + dx * share - x, ay + dy * share - y)
      if (miss < best) {
        best = miss
        cut = i
        end = [ax + dx * share, ay + dy * share]
      }
    }
    driven.setAttribute('d', 'M' + [...line.slice(0, cut), end].map((p) => p.map((n) => n.toFixed(1)).join(' ')).join('L'))
  }

  function tick(s) {
    const all = Array.isArray(s.trip) ? s.trip : []
    if (all.length !== rows.size || all.some((stop) => !rows.has(stop.id))) list(all)
    let done = 0
    for (const stop of all) {
      const row = rows.get(stop.id)
      if (stop.stamped) done++
      row.item.classList.toggle('wl-done', !!stop.stamped)
      row.item.classList.toggle('wl-tracked', !!stop.tracked)
      put(row.state, stop.tracked && s.place?.id === stop.id && typeof s.place.metres === 'number' ? far(s.place.metres) : stop.stamped ? say('trip.stamped') : '')
      row.track.disabled = !!stop.tracked
      row.start.disabled = !stop.canStart
      const guidePlace = layer.guide.forStop(stop.id)
      row.real.hidden = !guidePlace
      if (guidePlace?.photo?.file) {
        row.photo.hidden = false
        if (!row.photo.firstChild) row.photo.append(h('img', { src: new URL('../' + guidePlace.photo.file, import.meta.url), alt: guidePlace.title, loading: 'lazy', decoding: 'async' }))
      } else {
        row.photo.hidden = true
      }
      const pin = pins.get(stop.id)
      pin?.classList.toggle('wl-done', !!stop.stamped)
      pin?.classList.toggle('wl-tracked', !!stop.tracked)
    }
    const to = s.place?.name ? s.place : all.find((stop) => stop.tracked) ?? all.find((stop) => !stop.stamped)
    put(next.children[1], to?.name ?? say('trip.done'))
    put(next.children[2], typeof to?.metres === 'number' ? far(to.metres) : '')
    put(count, all.length ? say('trip.count', { done, all: all.length }) : '')
    place(s)
  }

  chart()
  return {
    tick,
    laid: () => chosen && rows.get(chosen)?.item.scrollIntoView({ block: 'nearest' }),
  }
}
