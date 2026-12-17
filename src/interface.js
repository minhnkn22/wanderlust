import { cliffAt } from './cliffAccess.js'
import { chartBuildings, streetGuide, paintTown } from './townChart'
import rangeIndex from './data/ranges.json'
import rangeStream from './assets/ranges.bin?inline&url'
import { cropland } from './fields'
import registration from './data/registration.json'
import roadbook from './data/roadbook.json'
import blockNetwork from './data/blockNetwork.json'
import townStreets from './data/townStreets.json'
import townTenants from './data/townTenants.json'
import { trailAt } from './reserves'
import { parkChart } from './parkGround'
import { movingScale } from './wayfinding'
import { chart } from './routeChart'
import './roadHUD.css'
import routeStops from './routeStops.json'
import orthoURL from './assets/pch.webp?inline'
import streets from './data/streets.json'
import { brand } from './roadside'
import sectors from './data/sectorKeys.json'
import credits from '../DATA.md?raw'
import { places, directions } from './navigation'
import './explore.css'
import highlandData from './data/highland.json'
import { nearestStop } from './services'
import { sectionAt } from './mileGround'
import { length, along, points } from './coast'
import { el, speedometer, toast } from './hud'
import { streetAt } from './district'
import { geography } from './builder'

const ortho = new Image()
ortho.src = orthoURL
export function prepare() {
  el('hud').insertAdjacentHTML(
    'beforeend',
    `
 <button id="trip" title="Travel map (T)"><svg viewBox="0 0 24 24"><path d="M3 5l6-3 6 3 6-3v17l-6 3-6-3-6 3zM9 2v17m6-14v17"/></svg> Travel</button>
 <div id="prompt"></div>
 <div id="credits"><a href="https://openfreemap.org" target="_blank">OpenFreeMap</a> · <a href="https://openmaptiles.org/" target="_blank">© OpenMapTiles</a> · <a href="https://openstreetmap.org/copyright" target="_blank">© OpenStreetMap contributors</a> · US Census TIGER/Line · <a id="dataLink" download="Wanderlust-districts.json">Map data</a> · <a id="artCredits" download="Wanderlust-credits.txt">Art credits</a> · <a href="#" id="malData">Coastal data</a></div>`,
  )
  el('malData').onclick = async (e) => {
    e.preventDefault()
    try {
      const tiles = {}
      for (const k of sectors)
        tiles[k] = JSON.parse(
          document.getElementById('block-' + k)?.textContent ??
            (await (await fetch('/geo/' + k + '.json')).text()),
        )
      const a = document.createElement('a')
      a.href = URL.createObjectURL(
        new Blob(
          [
            JSON.stringify({
              license: 'ODbL 1.0',
              copyright: '© OpenStreetMap contributors',
              road: points.map((row) => row.slice(0, 3)),
              streets,
              roadbook,
              registration,
              cropland,
              townStreets,
              blockNetwork,
              townTenants,
              ranges: {
                ...rangeIndex,
                encoding:
                  'zlib, low then high byte planes of signed int16 row deltas, zero is water',
                samples: rangeStream,
              },
              tiles,
            }),
          ],
          { type: 'application/json' },
        ),
      )
      a.download = 'Wanderlust-coastal-buildings.json'
      a.click()
      setTimeout(() => URL.revokeObjectURL(a.href), 60000)
    } catch {
      toast('Map data unavailable')
    }
  }
  el('artCredits').href = URL.createObjectURL(
    new Blob([credits], { type: 'text/plain;charset=utf-8' }),
  )
  el('dataLink').href = URL.createObjectURL(
    new Blob(
      [
        JSON.stringify({
          attribution:
            '© OpenStreetMap contributors via OpenFreeMap and OpenMapTiles',
          license: 'https://opendatacommons.org/licenses/odbl/1-0/',
          highwaySurvey: {
            id: highlandData.id,
            bridges: highlandData.bridges,
            access: highlandData.access,
            buildings: highlandData.buildings,
            step: highlandData.step,
            tiles: highlandData.tiles,
          },
          highwayStops: routeStops.map(
            ({ id, marker, s, gps, offset, roofs, surface }) => ({
              id,
              marker,
              s,
              gps,
              offset,
              roofs,
              origin: surface && [surface.x, surface.z],
            }),
          ),
          ...geography,
          landmarks: places.slice(13),
        }),
      ],
      { type: 'application/json' },
    ),
  )
  document.body.insertAdjacentHTML(
    'beforeend',
    '<div id="window" hidden></div>',
  )
  el('panel').querySelector('article').innerHTML =
    `<small>WANDERLUST &nbsp; / &nbsp; CALIFORNIA</small><h1>Paused</h1><button id="personalize">Customize driver &amp; vehicle · 8</button>
 <button id="pauseKeys">Keyboard controls　 ?</button>
 <a href="?lab=human" target="_blank" rel="noopener" style="display:block;color:#85f6d2;text-align:center;margin:12px 0">Open Motion Lab ↗</a>
 <button id="daybreak">Fast travel · Malibu Pier at sunset</button>
 <button id="recordTrip" title="Shift + R · Records the game canvas with current game sound only">Record drive · 5 min</button>
 <button id="resume">Resume</button>`
}
const routeName = (s) => sectionAt(s)[1]
const miles = (s) => Math.round(s / 1609.344)
export function hints(walk) {
  el('hints').innerHTML =
    '<button id="keyHelp" aria-label="Keyboard controls" title="Keyboard controls (?)"><svg width="20" height="16" viewBox="0 0 24 18" fill="none" stroke="currentColor" stroke-width="1.7"><rect x="1" y="1" width="22" height="16" rx="3"/><path d="M4 6h2m2 0h2m2 0h2m2 0h3M4 9h2m2 0h2m2 0h2m2 0h3M7 13h10"/></svg>Controls <kbd>?</kbd></button>'
  el('drive').hidden = walk
}
export function instruments(
  world,
  p,
  model,
  parked,
  nav,
  selected,
  dir,
  recovery,
) {
  const onRoad = world.id === 'route'
  const { x, z, angle } = p
  if (!parked) speedometer(p, model, selected)
  const localRoad = onRoad && cliffAt(x, z)
  const boundary = localRoad?.site?.tour.districtChange
  el('district').textContent = localRoad
    ? boundary && localRoad.d > boundary[0]
      ? boundary[1]
      : localRoad.site.tour.heading
    : onRoad
      ? routeName(p.s)
      : world.plan.name
  const local = world.data
  const branch = onRoad
    ? (nav?.street ?? streetGuide(p, nav?.goal, dir, recovery))
    : undefined
  el('street').textContent = onRoad
    ? (branch?.name ??
      (localRoad
        ? localRoad.link
          ? localRoad.site.tour.streets[localRoad.d < 615 ? 1 : 2]
          : localRoad.site.tour.turns
            ? localRoad.site.tour.streets[
                localRoad.site.tour.turns.filter((d) => localRoad.d > d).length
              ]
            : localRoad.site.name
        : 'Highway 1'))
    : streetAt(x, z, local.labels).name
  const c = el('map').getContext('2d')
  const big = el('deck').classList.contains('big')
  el('satellite').hidden = !(onRoad && x >= -19000 && x <= -12520)
  const rect = el('liveMap')
  if (!rect.clientWidth || !rect.clientHeight) return
  const w = big ? Math.max(rect.clientWidth, 335) : 340,
    h = (w * rect.clientHeight) / rect.clientWidth
  const density = big ? 1.6 : 1.5,
    width = Math.round(w * density),
    height = Math.round(h * density)
  if (c.canvas.width !== width || c.canvas.height !== height) {
    c.canvas.width = width
    c.canvas.height = height
  }
  const day = !el('deck').classList.contains('dusk')
  c.save()
  c.scale(width / w, height / h)
  c.fillStyle = day ? '#e7ece8' : '#182433'
  c.fillRect(0, 0, w, h)
  const state = c.canvas.dataset
  const zoom = Number(state.zoom || 1)
  const target = movingScale(onRoad, parked, p.speed)
  const base =
    state.mode === world.id
      ? Number(state.base) + (target - Number(state.base)) * 0.24
      : target
  state.mode = world.id
  state.base = base
  const scale = base * zoom * (big ? 0.76 : 1)
  state.scale = scale
  const overview = state.fit === 'yes'
  const overviewButton = el('mapFit')
  overviewButton.setAttribute('aria-pressed', String(overview))
  overviewButton.title = overview ? 'Return to follow mode' : 'Fit full route'
  el('followMap').hidden = !overview && zoom === 1
  if (overview || scale < 0.078) {
    const k = chart(
      c,
      w,
      h,
      world,
      p,
      nav,
      day,
      big,
      overview ? 0 : scale,
      undefined,
      branch,
    )
    state.chart = k
    c.restore()
    return
  }
  const cx = w / 2,
    cy = h * (parked ? 0.58 : 0.69)
  c.translate(cx, cy)
  c.rotate(angle)
  const reach = Math.hypot(cx, cy) / scale + 30
  c.lineCap = c.lineJoin = 'round'
  c.scale(scale, scale)
  c.translate(-x, -z)
  const path = (pts, color, w) => {
    c.beginPath()
    for (let i = 0; i < pts.length; i += 2) c.lineTo(pts[i], pts[i + 1])
    if (w) {
      c.strokeStyle = color
      c.lineWidth = w
      c.stroke()
    } else {
      c.fillStyle = color
      c.fill()
    }
  }
  if (onRoad) {
    const aerial =
      el('map').dataset.satellite === 'true' &&
      ortho.naturalWidth &&
      x >= -19000 &&
      x <= -12520
    if (aerial) c.drawImage(ortho, -19000, -3980, 6480, 1880)
    const labels = []
    if (big && p.s < 47500) {
      for (const [left, top, right, bottom, k, name, pts] of streets) {
        if (
          left > x + reach ||
          right < x - reach ||
          top > z + reach ||
          bottom < z - reach
        )
          continue
        if (name) {
          labels.push([name, ...pts])
          continue
        }
        if (aerial) continue
        if (!k) path(pts, day ? '#cedecc' : '#213b37')
        else
          path(
            pts,
            day ? (k === 1 ? '#fbfcf9' : 'white') : '#475b6a',
            Math.max(1.2 / scale, k * 2.8),
          )
      }
      const taken = []
      c.save()
      c.textAlign = 'center'
      c.lineWidth = 2
      c.font = '500 8px Inter'
      for (const [name, bx, bz] of labels) {
        const u =
            ((bx - x) * Math.cos(angle) - (bz - z) * Math.sin(angle)) * scale,
          v = ((bx - x) * Math.sin(angle) + (bz - z) * Math.cos(angle)) * scale
        if (
          Math.abs(u) < 54 ||
          Math.abs(u) > cx ||
          v < -cy + 30 ||
          v > h - cy - 30 ||
          taken.some(([a, b]) => Math.abs(a - u) < 84 && Math.abs(b - v) < 31)
        )
          continue
        c.save()
        c.translate(bx, bz)
        c.rotate(-angle)
        c.scale(1 / scale, 1 / scale)
        c.strokeStyle = day ? '#ffffff' : '#172439'
        c.strokeText(name, 0, 0)
        c.fillStyle = day ? '#748278' : '#acbdcb'
        c.fillText(name, 0, 0)
        c.restore()
        taken.push([u, v])
      }
      c.restore()
    }
    const line = []
    for (
      let d = Math.max(0, p.s - reach);
      d < Math.min(length, p.s + reach);
      d += Math.max(2, 7 / scale)
    ) {
      const a = along(d)
      line.push(a.x, a.z)
    }
    const sea = [],
      coast = []
    for (let d = p.s - reach; d < p.s + reach; d += Math.max(5, 13 / scale)) {
      const q = along(d),
        off = Math.max(q.coast, 32),
        u = Math.cos(q.angle),
        v = -Math.sin(q.angle)
      sea.push(q.x - u * off, q.z - v * off)
      coast.unshift(q.x - u * (reach * 2 + off), q.z - v * (reach * 2 + off))
    }
    const ocean = c.createLinearGradient(
      x - reach * 0.5,
      z - reach * 0.5,
      x + reach * 0.5,
      z + reach * 0.5,
    )
    ocean.addColorStop(0, day ? '#72c6fa' : '#134766')
    ocean.addColorStop(1, day ? '#9ee7e5' : '#136391')
    if (!aerial) path([...sea, ...coast], ocean)
    if (!aerial) path(sea, day ? '#ffefd2' : '#63c7fd49', 5 / scale)
    const trail = parked && trailAt(p.s)
    if (trail) parkChart(c, trail, day, scale, angle)
    c.fillStyle = day ? '#cfd7d6' : '#364957'
    for (const block of aerial ? [] : world.group.userData.sectors.values()) {
      for (const [bx, bz, w, h, rot, , s] of block.rows
        ? chartBuildings(block.rows)
        : []) {
        if (Math.abs(s - p.s) > reach) continue
        c.save()
        c.translate(bx, bz)
        c.rotate(-rot)
        c.fillRect(-w / 2, -h / 2, w, h)
        c.restore()
      }
    }
    if (!aerial)
      paintTown(c, { x, z, cx, cy, w, h, angle, scale, reach, day }, branch)
    if (Math.abs(p.s - 17698) < reach + 270) {
      path(
        [-16292, -2941, -16174, -2728],
        aerial ? '#eee2bd' : '#b28e63',
        Math.max(10, 2 / scale),
      )
    }
    path(line, day ? '#b3c2cd' : '#879bac', (big ? 10 : 18) / scale)
    path(line, day ? '#fff' : '#354962', (big ? 8 : 13) / scale)
    path(line, day ? '#ffb256' : '#fbe3ae', (big ? 3 : 7) / scale)
    if (big) {
      const marker = (alongRoad, across, label, size, color) => {
        const q = along(alongRoad)
        c.save()
        c.translate(
          q.x + across * Math.cos(q.angle),
          q.z - across * Math.sin(q.angle),
        )
        c.rotate(-angle)
        c.scale(1 / scale, 1 / scale)
        c.fillStyle = color
        c.font = '600 ' + size + 'px Barlow'
        c.textAlign = 'center'
        c.fillText(label, 0, 0)
        c.restore()
      }
      if (Math.abs(p.s - 17698) < reach + 100)
        marker(17698, -155, 'Malibu Pier', 11, aerial ? '#fff' : '#3d5161')
      const coast = along(p.s).coast
      if (coast * scale < 108)
        marker(
          p.s,
          -120 / scale,
          'P A C I F I C   O C E A N',
          8,
          day ? '#337c9e' : '#9adaffbf',
        )
      const sign = along(p.s - 62 / scale)
      if (sign.s >= 0) {
        c.save()
        c.translate(sign.x, sign.z)
        c.rotate(-angle)
        c.scale(1 / scale, 1 / scale)
        c.fillStyle = '#117758'
        c.strokeStyle = '#c1efdc'
        c.lineWidth = 1
        c.beginPath()
        c.roundRect(-8, -9, 16, 18, [6, 6, 8, 8])
        c.fill()
        c.stroke()
        c.textAlign = 'center'
        c.fillStyle = 'white'
        c.font = 'bold 12px Barlow'
        c.fillText('1', 0, 4)
        c.restore()
      }
    }
    const station = along(nearestStop(p.s))
    if (Math.abs(station.s - p.s) < reach * 0.83) {
      c.save()
      c.translate(
        station.x + 14 * Math.cos(station.angle),
        station.z - 14 * Math.sin(station.angle),
      )
      c.rotate(-angle)
      c.scale((big ? 0.36 : 0.68) / scale, (big ? 0.36 : 0.68) / scale)
      c.translate(31, 0)
      c.fillStyle = '#19755f'
      c.beginPath()
      c.arc(0, 0, 33, 0, 7)
      c.fill()
      c.fillStyle = '#fff'
      c.font = 'bold 26px sans-serif'
      c.textAlign = 'center'
      c.fillText(model.electric ? 'EV' : 'GAS', 0, 9)
      if (big) {
        const dir = Math.cos(angle - station.angle) > 0 ? 1 : -1
        c.textAlign = dir > 0 ? 'left' : 'right'
        c.lineWidth = 6
        c.strokeStyle = day ? 'white' : '#172439'
        c.fillStyle = day ? '#293547' : '#fff'
        const label = brand(station.s)[0]
        c.strokeText(label, dir * 46, 0)
        c.fillText(label, dir * 46, 0)
        c.font = '600 21px Barlow'
        c.fillStyle = day ? '#198865' : '#86eac8'
        const dist = Math.abs(p.s - station.s)
        const sub =
          (dist < 305
            ? Math.round(dist * 3.281) + ' ft'
            : (dist / 1609.344).toFixed(1) + ' mi') + '  •  Open'
        c.strokeText(sub, dir * 46, 27)
        c.fillText(sub, dir * 46, 27)
      }
      c.restore()
    }
  } else {
    for (let poly of local.sea) path(poly, day ? '#86d8f7' : '#337e9c')
    for (let poly of local.pier) path(poly, '#b3946f')
    for (let [w, pts] of local.roads) {
      if (
        Math.abs(pts[0] - x) > reach + 270 ||
        Math.abs(pts[1] - z) > reach + 270
      )
        continue
      if (w > 3)
        path(pts, day ? 'white' : w > 10 ? '#ece8df' : '#637583', w * 0.78)
    }
    const pin = (px, pz, t, bg) => {
      c.save()
      c.translate(px, pz)
      c.rotate(-angle)
      c.scale(1 / scale, 1 / scale)
      c.fillStyle = bg
      c.beginPath()
      c.arc(0, 0, 17, 0, Math.PI * 2)
      c.fill()
      c.fillStyle = 'white'
      c.textAlign = 'center'
      c.font = 'bold 22px sans-serif'
      c.fillText(t, 0, 8)
      c.restore()
    }
    if (scale > 0.25) {
      const seen = []
      c.font = '600 ' + (big ? 13 : 15) + 'px Inter'
      c.textAlign = 'center'
      for (const [name, pts] of local.labels) {
        const a = pts[0],
          b = pts[1],
          dx = a - x,
          dz = b - z
        if (Math.abs(dx) > reach || Math.abs(dz) > reach) continue
        const u = (dx * Math.cos(angle) - dz * Math.sin(angle)) * scale,
          v = (dx * Math.sin(angle) + dz * Math.cos(angle)) * scale
        if (
          Math.abs(u) > cx - 39 ||
          v < -cy + 25 ||
          v > h - cy - 30 ||
          Math.hypot(u, v) < 57 ||
          seen.some(([a, b]) => Math.abs(u - a) < 139 && Math.abs(v - b) < 42)
        )
          continue
        seen.push([u, v])
        c.save()
        c.translate(a, b)
        c.rotate(-angle)
        c.scale(1 / scale, 1 / scale)
        c.lineWidth = 4
        c.strokeStyle = day ? '#ffffff' : '#162437'
        c.strokeText(name, 0, 0)
        c.fillStyle = day ? '#435964' : '#c2d3e5'
        c.fillText(name, 0, 0)
        c.restore()
      }
    }
    for (const v of world.plan.businesses)
      pin(v.footprint.x, v.z, v.room.pin, v.paint)
    if (parked) pin(parked.x, parked.z, 'P', '#2873cb')
    pin(...local.entry, '1', '#148369')
  }
  if (nav) {
    const route =
      branch?.station != null && nav.goal
        ? directions(world, { ...p, s: branch.station }, nav.goal, !!parked)
        : nav
    c.save()
    c.lineJoin = 'round'
    c.lineCap = 'round'
    path(route.line, day ? '#fff' : '#133349', 13 / scale)
    path(route.line, day ? '#1069ff' : '#45e1ff', 9 / scale)
    c.restore()
    const px = route.line.at(-2),
      pz = route.line.at(-1)
    if (
      (!onRoad || route.d < 4400) &&
      Math.hypot(px - x, pz - z) * scale < 200
    ) {
      c.beginPath()
      c.arc(px, pz, 11 / scale, 0, 7)
      c.fillStyle = '#ff7154'
      c.fill()
    }
  }
  c.restore()
  c.save()
  c.scale(width / w, height / h)
  c.translate(cx, cy)
  c.scale(big ? 0.65 : 0.82, big ? 0.65 : 0.82)
  c.beginPath()
  c.arc(0, 0, 49, 0, 7)
  c.fillStyle = '#1788ff29'
  c.fill()
  c.translate(-200, -200)
  c.beginPath()
  c.moveTo(200, 172)
  c.lineTo(221, 220)
  c.lineTo(200, 213)
  c.lineTo(179, 220)
  c.closePath()
  c.fillStyle = day ? '#1675fa' : '#ffce4b'
  c.strokeStyle = day ? '#ffffff' : '#111f33'
  c.lineWidth = 7
  c.stroke()
  c.fill()
  c.restore()
}
