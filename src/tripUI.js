import { cliffAt } from './cliffAccess.js'
import { highwayReturn } from './townDrive'
import { neighbors } from './roadside'
import { el, toast } from './hud'
import { compass, highwayProjection, streetProjection } from './routePosition'
import registration from './data/registration.json'
import survey from './builder/bigSur.json'
import { along, length, stops, points } from './coast'
import { chart } from './routeChart'
import { clock, service } from './journey'
import {
  distance,
  places,
  region,
  directions,
  serviceTarget,
} from './navigation'
import './trip.css'
const icons = {
  battery: 'M2 6h18v12H2z M22 10v4 M12 8l-3 4h4l-3 4',
  food: 'M5 3v7q3 3 6 0V3 M8 3v18 M18 3q-5 5-3 11h3 M18 3v18',
  energy: 'M21 13A9 9 0 0 1 11 3a9 9 0 1 0 10 10Z',
  water: 'M12 2C8 8 5 11 5 15a7 7 0 0 0 14 0c0-4-4-9-7-13z M8 15q0 3 3 3',
  comfort: 'M5 3h13v5H5z M4 11h16q0 7-9 7t-7-7z M9 18v3h7l-1-3 M8 5h2',
  fuel: 'M3 21h12 M5 21V3h9v18 M6 10h7 M14 12h2q1 0 1 2v3a2 2 0 0 0 4 0V8l-4-4 M21 10h-2V7',
  auto: 'M2.5 12a9.5 9.5 0 1 0 19 0 9.5 9.5 0 1 0-19 0 M3 11q9-4 18 0 M4 12q6 1 7 9 M20 12q-6 1-7 9 M11 12h2',
}
const icon = (type) =>
  '<svg viewBox="0 0 24 24"><path d="' + icons[type] + '"/></svg>'
const names = {
  food: 'Food',
  water: 'Water',
  comfort: 'Restroom',
  energy: 'Energy',
  fuel: 'Gas',
}
export function dashboard(toggle, check, model = 3) {
  el('hud').insertAdjacentHTML(
    'beforeend',
    `
 <button id="status" aria-label="Trip needs and supplies (B)"><strong id="clock"></strong>${Object.keys(
   names,
 )
   .map(
     (k) =>
       `<span id="${k}Status">${icon(k === 'fuel' && model === 3 ? 'battery' : k)}<span class="bar"><span></span></span></span>`,
   )
   .join('')}</button>
 <button id="pilot" title="Autopilot · walk, drive and manage needs (G)">${icon('auto')}<span>Cruise</span></button>
 <div id="guidance"></div>`,
  )
  el('status').onclick = check
  el('pilot').onclick = toggle
}
export function tripHUD(t, model, onFoot, station) {
  if (t.lastGauge !== model) {
    t.lastGauge = model
    el('fuelStatus').querySelector('svg').outerHTML = icon(
      model === 3 ? 'battery' : 'fuel',
    )
  }
  el('clock').textContent = clock(t.hour)
  for (let k in names) {
    const v = k === 'fuel' ? t.tanks[model] : t[k]
    const item = el(k + 'Status')
    item.title =
      (model === 3 && k === 'fuel' ? 'Battery' : names[k]) +
      ' · ' +
      Math.round(v) +
      '% remaining'
    item.querySelector('.bar span').style.width = v + '%'
    item.classList.toggle('low', v < 25)
  }
  const n = t.nav
  el('pilot').classList.toggle('active', !!(t.auto || t.footAssist))
  el('pilot').querySelector('span').textContent = t.footAssist
    ? 'Auto on'
    : t.auto
      ? 'Auto on'
      : 'Autopilot'
  el('guidance').innerHTML = t.footAssist
    ? '<b>' +
      t.footAssist +
      '</b><span>' +
      (n?.onFoot
        ? (n.d > 1000
            ? (n.d / 1000).toFixed(1) + ' km'
            : Math.ceil(n.d) + ' m') + ' · '
        : '') +
      'G · Take over</span>'
    : onFoot && t.destination?.onward
      ? '<b>Breakfast at ' +
        t.destination.name +
        '</b><span>First stop on the coast</span>'
      : typeof t.breakAt === 'number'
        ? '<b>' +
          (places.find((v) => v.lodge && v.s === t.breakAt)?.name ||
            'Service stop') +
          ' · ' +
          distance(t.breakAt - station) +
          '</b><span>Autopilot · G to take over</span>'
        : n
          ? cueCard(n, t.destination)
          : t.auto
            ? '<b>' +
              (model === 3 ? 'FSD' : 'Cruise') +
              ' · ' +
              (t.localAssist
                ? Math.min(t.limit, t.rain > 0.32 ? 40 : 60)
                : t.limit) +
              ' mph · ' +
              (t.localAssist
                ? 'Town'
                : t.dir > 0
                  ? 'Northbound'
                  : 'Southbound') +
              '</b><span>− / + speed   ·   Steer or brake to take over</span>'
            : ''
}
const iconsTurn = {
  straight: 'M12 21V3M5 10l7-7 7 7',
  left: 'M18 21v-8q0-5-5-5H4m6-6L4 8l6 6',
  right: 'M6 21v-8q0-5 5-5h9m-6-6 6 6-6 6',
  uturn: 'M19 21V9a7 7 0 0 0-14 0v7m-4-4 4 4 4-4',
  arrive: 'M5 22V3h15l-3 5 3 5H5',
}
function cueCard(n, dest) {
  const a = n.next || { kind: 'straight', d: n.d, label: n.instruction }
  const next = n.then
  const caption = next
    ? 'Then ' +
      (next.kind === 'left'
        ? 'left'
        : next.kind === 'right'
          ? 'right'
          : 'turn around') +
      ' on ' +
      next.label
    : (n.caption || dest.name) + ' · ' + distance(n.total ?? n.d)
  return `<div class="turnCue"><svg viewBox="0 0 24 24"><path d="${iconsTurn[a.kind]}"/></svg><div><b>${a.d < 10 ? 'Now' : distance(a.d)} <strong>${a.label}</strong></b><span>${caption}</span></div></div>`
}
let locate
export function planner(
  area,
  p,
  t,
  choose,
  jump,
  close,
  checkpoints,
  chapter,
  direction,
  drawFrame,
) {
  let selected =
    places.find((place) => place.name === t.destination?.name) ||
    t.destination ||
    places[area.plan?.station === length ? 0 : stops.length - 1]
  const destinations = [...places]
  if (area.id === 'route') {
    const next = serviceTarget(p)
    destinations.unshift(
      next,
      ...neighbors(p, length).filter((v) => v.s !== next.s),
    )
  }
  const rental = serviceTarget(
    area.id === 'route'
      ? p
      : {
          s: p.s,
          angle:
            along(p.s).angle + (area.plan?.station === length ? Math.PI : 0),
        },
  )
  destinations.push({
    ...rental,
    name: 'Swell Car Rental · ' + rental.name.split(' · ')[0],
    rental: true,
  })
  el('window').innerHTML =
    `<section class="atlas"><button class="close" aria-label="Close">×</button>
 <small>CALIFORNIA &nbsp; / &nbsp; HIGHWAY 1</small>
 <h1>Where to next?</h1>
 <div class="atlas-layout"><div>
 <div class="atlasBox"><canvas id="routeMap" width="740" height="720" aria-label="Travel map. Scroll to zoom and drag to pan."></canvas><div class="atlasTools"><button id="farther" aria-label="Zoom out">−</button><button id="fitTravel">Fit route</button><button id="nearer" aria-label="Zoom in">+</button></div></div>
 <div id="pinpoint" role="group" aria-label="Compare your current view">
 <span id="pinPosition"></span>
 <div><a id="compareView" target="_blank" rel="noopener noreferrer">Compare here ↗</a><a id="earthView" target="_blank" rel="noopener noreferrer">Earth ↗</a><a id="roadView" target="_blank" rel="noopener noreferrer">Street View ↗</a></div>
 </div>
 <p id="summary"></p></div>
 <div>
 <input id="search" type="search" placeholder="Try “vista”, towns or landmarks" aria-label="Search mapped places">
 <div id="stops"></div>
 <button id="chapter">Explore the coast　↗</button><button id="navigate" class="primary">Directions</button>
 <div class="choices"><button id="autogo">Hands-free</button><button id="fast">Fast travel</button></div>
 <div class="choices"><button id="coast">${area.id === 'route' ? 'Reverse' : 'Join highway'}</button><button id="checkpoints">Checkpoints</button>${t.destination ? '<button id="cancelRoute">End route</button>' : ''}</div>
 </div></div></section>`
  el('window').querySelector('.close').onclick = close
  // Track the live camera, even as a driver passes into a new district
  // with the travel map open. External imagery opens only on a user click.
  const pinpoint = () => {
    const geo = area.plan?.geo,
      main = area.id === 'route'
    el('pinpoint').hidden = !main && !geo
    if (!main && !geo) return
    locate ??= highwayProjection(points, survey.tie, registration.offsets)
    const byway = main && cliffAt(p.x, p.z)
    const { lat, lon } = byway
      ? streetProjection(byway.site.tour.geo, byway.site.local(p))
      : main
        ? locate(p)
        : streetProjection(geo, p)
    const dir = direction()
    const bearing = compass(dir.x, dir.z, geo?.rotation ?? 0)
    const coords = lat.toFixed(6) + ',' + lon.toFixed(6)
    const angle = bearing.toFixed(2)
    el('pinPosition').textContent =
      lat.toFixed(5) +
      '°  ' +
      lon.toFixed(5) +
      '°   ·   ' +
      String(Math.round(bearing) % 360).padStart(3, '0') +
      '°'
    el('compareView').hidden = !!byway || !main || location.protocol === 'file:'
    if (main)
      el('compareView').href =
        './coast.html?station=' + p.s.toFixed(2) + '&heading=' + angle
    el('earthView').href =
      'https://earth.google.com/web/@' +
      coords +
      ',0a,650d,60y,' +
      angle +
      'h,55t,0r'
    el('roadView').href =
      'https://www.google.com/maps/@?api=1&map_action=pano&viewpoint=' +
      coords +
      '&heading=' +
      angle +
      '&pitch=0&fov=60'
  }
  pinpoint()
  el('pinpoint').addEventListener('click', pinpoint, true)
  // An explicit Compare click transfers one frame between two local tabs.
  // Use an ephemeral channel, never put pixels in a URL or saved game.
  const compare = el('compareView')
  compare.onclick = () => {
    if (!('BroadcastChannel' in window) || !drawFrame) return
    const token = crypto.getRandomValues(new Uint32Array(3)).join('-')
    const channel = new BroadcastChannel('wanderlust-view-' + token)
    compare.hash = 'view-' + token
    let ready = false,
      frame = null
    const expire = setTimeout(() => channel.close(), 45000)
    const send = () => {
      if (!ready || !frame) return
      channel.postMessage(frame)
      clearTimeout(expire)
      channel.close()
    }
    channel.onmessage = (event) => {
      if (event.data === 'ready') {
        ready = true
        send()
      }
    }
    drawFrame().toBlob(
      (blob) => {
        frame = blob
        send()
      },
      'image/jpeg',
      0.94,
    )
  }
  const canvas = el('routeMap'),
    lens = { factor: 1, x: 0, y: 0 }
  let lastGoal, lastArea, drag, redraw
  const reset = () => Object.assign(lens, { factor: 1, x: 0, y: 0 })
  function zoom(f, x = 0, y = 0) {
    const k = Math.min(1024, Math.max(0.55, lens.factor * f))
    lens.x = x + ((lens.x - x) * k) / lens.factor
    lens.y = y + ((lens.y - y) * k) / lens.factor
    lens.factor = k
    redraw()
  }
  canvas.onwheel = (e) => {
    e.stopPropagation()
    e.preventDefault()
    zoom(
      e.deltaY > 0 ? 0.8 : 1.25,
      (e.offsetX / canvas.clientWidth - 0.5) * canvas.width,
      (e.offsetY / canvas.clientHeight - 0.5) * canvas.height,
    )
  }
  canvas.onpointerdown = (e) => {
    canvas.setPointerCapture(e.pointerId)
    drag = e
  }
  canvas.onlostpointercapture = () => {
    drag = null
  }
  canvas.onpointermove = (e) => {
    if (!drag) return
    lens.x += ((e.clientX - drag.clientX) * canvas.width) / canvas.clientWidth
    lens.y += ((e.clientY - drag.clientY) * canvas.height) / canvas.clientHeight
    drag = e
    redraw()
  }
  el('nearer').onclick = () => zoom(1.7)
  el('farther').onclick = () => zoom(1 / 1.7)
  el('fitTravel').onclick = () => {
    reset()
    redraw()
  }
  const draw = () => {
    const local = area.id === selected.id && area.id !== 'route'
    const plan = directions(area, p, selected)
    if (lastGoal !== selected || lastArea !== area) reset()
    lastArea = area
    lastGoal = selected
    redraw = () => {
      const w = (canvas.width = Math.max(
        300,
        Math.round(canvas.clientWidth * 1.5),
      ))
      const h = (canvas.height = Math.max(
        180,
        Math.round(canvas.clientHeight * 1.5),
      ))
      const c = canvas.getContext('2d')
      c.fillStyle = '#182433'
      c.fillRect(0, 0, w, h)
      canvas.dataset.scale = chart(
        c,
        w,
        h,
        area,
        p,
        { ...plan, goal: selected },
        false,
        true,
        0,
        lens,
      )
    }
    redraw()
    const d = local ? plan.d : Math.abs(p.s - selected.s)
    el('summary').innerHTML =
      '<b>' +
      selected.name +
      ' · ' +
      distance(d) +
      (selected.excursion && !local ? ' to transfer' : '') +
      '</b><br>' +
      (selected.excursion
        ? selected.excursion.road +
          ' · ' +
          selected.excursion.address +
          ' · ' +
          selected.excursion.stalls +
          ' stalls up to ' +
          selected.excursion.kw +
          ' kW<br>Fast transfer from ' +
          selected.excursion.from +
          ' · Rejoin the coast at ' +
          selected.excursion.to
        : selected.lodge
          ? 'Motor lodge · Check in for a 2-hour nap or an 8-hour stay'
          : selected.hotel
            ? (selected.address ? selected.address + ' · ' : '') +
              'Autopilot to reception'
            : local
              ? 'Town assist · Walk from drop-off'
              : selected.id === 'route'
                ? selected.rental
                  ? 'Park, exit with F and walk into the blue shop left of the café. Press E at the counter.'
                  : 'Highway 1 · Roadside destination'
                : 'Highway 1 · Town assist on arrival')
    el('navigate').textContent = 'Directions to ' + selected.name
    el('autogo').disabled = false
    el('fast').disabled =
      !selected.district &&
      !selected.pier &&
      !selected.venue &&
      selected.id !== 'route'
  }
  function list() {
    const q = el('search').value.trim().toLowerCase()
    const options = destinations.filter((d) =>
      (
        d.name +
        ' ' +
        region(d.id) +
        ' ' +
        (d.keywords || '') +
        (d.rental
          ? ' rent rentals hire vehicle swap'
          : d.service && !d.lodge
            ? ' ev charging charger fuel coffee gas'
            : '')
      )
        .toLowerCase()
        .includes(q),
    )
    el('stops').innerHTML = options.length
      ? options
          .map(
            (d, i) =>
              `<button data-stop="${places.indexOf(d)}" class="${d === selected ? 'selected' : ''}">${d.name}<em>${d.id === 'route' ? distance(d.s - p.s) : region(d.id)}</em></button>`,
          )
          .join('')
      : '<p>No mapped places match.</p>'
    el('stops')
      .querySelectorAll('button')
      .forEach(
        (b, i) =>
          (b.onclick = () => {
            selected = options[i]
            list()
            draw()
          }),
      )
    if (q && options.length && !options.includes(selected)) {
      selected = options[0]
      list()
      draw()
    }
    el('navigate').disabled = !options.length
    if (!options.length) el('fast').disabled = el('autogo').disabled = true
    else draw()
  }
  list()
  draw()
  el('search').oninput = list
  el('navigate').onclick = () => choose(selected, false)
  el('autogo').onclick = () => choose(selected, true)
  el('fast').onclick = () =>
    jump(
      selected.id,
      selected.s,
      false,
      !!selected.pier,
      selected.venue,
      selected,
    )
  el('coast').onclick = () =>
    area.plan
      ? choose(highwayReturn(area.plan, length), true)
      : jump(
          'route',
          p.s,
          area.id === 'route'
            ? Math.cos(p.angle - along(p.s).angle) > 0
            : area.plan?.station === length,
        )
  el('checkpoints').onclick = checkpoints
  el('chapter').onclick = chapter
  if (el('cancelRoute')) el('cancelRoute').onclick = () => choose(null, false)
  let previous = -1
  return (current, time) => {
    if (current === area && time - previous < 0.65) return
    previous = time
    area = current
    pinpoint()
    el('coast').textContent = area.id === 'route' ? 'Reverse' : 'Join highway'
    if (!el('navigate')?.disabled && el('routeMap')) draw()
  }
}
