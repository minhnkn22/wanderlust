// Node-only content compiler. The native game consumes the result offline.
import { readFileSync, statSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import assert from 'node:assert/strict'
import { along, project } from '../src/drivePath.js'
import crossing from '../src/data/pierCrossing.json' with { type: 'json' }
import { stationPoints } from '../src/roadBreak.js'
import {
  nearestStop,
  bayX,
  chargerZ,
  pumpZ,
  apronHalfLength,
  stationRoofs,
} from '../src/serviceLayout.js'
import { landing } from '../src/boarding.js'
import { driverOptics, driverSeat } from '../src/cabinSystems.js'
import { models } from '../src/vehicles.js'
import { performanceRange, mph } from '../src/powertrain.js'
import { authority } from '../src/tireForces.js'
import { goods } from '../src/goods.js'
import { mainLane, passingLane } from '../src/traffic.js'
import { shore, offshore, gatePosts, picnic } from '../src/pierLayout.js'
import { tables, benches, cafe } from '../src/terrace.js'
import chapter from '../src/builder/malibu.json' with { type: 'json' }
import { crossingAt } from '../src/townNetwork.js'
import { gateAt } from '../src/swell.js'
import { nearestVista } from '../src/stops.js'
import { from as lotFrom, to as lotTo } from './lot.mjs'

const file = process.argv[2]
if (!file) throw Error('Provide the path to data/route.json')
const origin = [-15000, 0, -3000]
const xyz = (x, z) => [x - origin[0], 0, z - origin[2]]
const start = 15100,
  end = 18000
const stop = (id) => chapter.stops.find((q) => q.id === id)
const pier = stop('pier'),
  dunes = stop('dunes'),
  point = stop('point')
const shop = nearestStop(dunes.station)
const model = models.find((v) => v.electric)
assert.equal(shop, 15444)
assert.equal(pier.station, 17698)

// Mirror the local PCH subset of coast.railSpan. No highway interchanges,
// district approaches, active ridge or channel camps in these 2900 m.
function railAt(at) {
  const s = Math.floor(at / 6) * 6
  return (
    s % 144 > 12 &&
    !crossingAt(s + 3, 6) &&
    !nearestVista(s + 3, 31) &&
    Math.abs(s - pier.station) >= 24 &&
    Math.abs(s - nearestStop(s)) >= 26 &&
    !gateAt(s) &&
    !(s + 6 > lotFrom && s < lotTo)
  )
}
// journey.roadLimit's squared velocity envelope, including both tie-ins.
const bends = []
for (let s = start - 400; s <= end + 400; s += 4) {
  const curve = Math.abs(along(s + 4).angle - along(s - 4).angle) / 8
  const v2 = Math.max(10, 3.04 * (1 / Math.max(0.0001, curve) - mainLane))
  if (bends.length) bends[bends.length - 1] = Math.min(bends.at(-1), v2)
  bends.push(v2)
}
const north = [...bends],
  south = [...bends]
for (let i = bends.length - 2; i >= 0; i--)
  north[i] = Math.min(north[i], north[i + 1] + 23.2)
for (let i = 1; i < bends.length; i++)
  south[i] = Math.min(south[i], south[i - 1] + 23.2)
const samples = []
for (let s = start; s <= end; s++) {
  const { x, z, angle } = along(s)
  const i = 100 + (s - start) / 4
  const speed = (a) =>
    a[Math.floor(i)] * (1 - (i % 1)) + a[Math.ceil(i)] * (i % 1)
  const row = [
    x - origin[0],
    z - origin[2],
    angle,
    speed(north),
    speed(south),
    +railAt(s),
  ]
  assert(row.every(Number.isFinite))
  samples.push(row)
}
// Near-road oriented footprints from architecture.hillsides, without the
// terrain-height rejection used on the far slopes of the rendered sectors.
const walls = []
for (
  let i = Math.floor((start - 100) / 600);
  i <= Math.floor((end + 100) / 600);
  i++
) {
  const rows = JSON.parse(
    readFileSync(new URL('../public/geo/' + i + '.json', import.meta.url)),
  )
  for (const [x, z, w, d, angle, , s] of rows) {
    const p = project(x, z, s, 500),
      a = angle - along(s).angle
    const radius = (w * Math.abs(Math.cos(a)) + d * Math.abs(Math.sin(a))) / 2
    if (
      p.s < start - 60 ||
      p.s > end + 60 ||
      p.d - radius < 9 ||
      p.d - radius > 25 ||
      (Math.abs(s - nearestStop(s)) < 42 && p.d < 49) ||
      (p.side < 0 &&
        (Math.abs(s - 15330) < 145 ||
          Math.abs(s - 17700) < 52 ||
          p.d + Math.min(w, d) * 0.42 > p.coast))
    )
      continue
    walls.push([xyz(x, z), angle, w / 2, d / 2])
  }
}
// src/pier.js owns these OSM platform tie-points in a renderer module.
// Keep them in this content adapter, outside the native controller.
const deck = {
  origin: xyz(-16281.63, -2922.66),
  yaw: Math.atan2(107.41, 194.59),
  solids: [...shore, ...offshore, ...gatePosts, ...picnic].map((q) => [
    q.x,
    q.z,
    q.width / 2 + 0.21,
    q.depth / 2 + 0.21,
  ]),
  outfitter: chapter.outfitter,
  tables,
  benches,
  cafe,
  rows: Array.from(
    { length: 8 },
    (_, i) => chapter.drive.promenade[1][1] + 20 * i,
  ),
  gate: chapter.drive.promenade[0],
}
assert(
  Math.abs(project(-16281.63, -2922.66, pier.station).s - pier.station) < 1,
)
const destinations = {
  shop: { s: shop, x: bayX, name: 'Moonbucks' },
  pier: {
    s: pier.station, x: pier.pullout, name: pier.name,
    // Enter the turnout beyond the sign shaft before aligning at the stop.
    approach: { direction: 1, begin: 36, align: 14, settle: 8, offset: -0.42 },
  },
  point: { s: point.station, x: mainLane, name: point.name },
  dunes: { s: dunes.station, x: mainLane, name: dunes.name },
}
for (const d of Object.values(destinations))
  assert(d.s >= start && d.s <= end && Number.isFinite(d.x))
const juniper = JSON.parse(
  readFileSync(new URL('../lab/vehicles/juniper.json', import.meta.url)),
)
const route = {
  version: 1,
  origin,
  start,
  end,
  samples,
  walls,
  posts: [-1, 1].map((side) => ({
    station: crossing.station,
    offset: side * crossing.offset,
    radius: crossing.radius,
    top: crossing.top,
  })),
  deck,
  destinations,
  home: {
    id: 'carbon-studio', name: 'Carbon Beach Studio', parking: 'dunes',
    s: dunes.station - 21, offset: -19, angle: Math.PI / 2, floor: 0.04,
  },
  shop: { ...stationPoints, chargerZ, pumpZ, apronHalfLength, roofs: stationRoofs },
  vehicle: {
    ...model,
    roof: juniper.dimensions.height,
    socket: juniper.chargePort.socket,
    rear:
      juniper.dimensions.wheelbase / 2 + juniper.dimensions.rearOverhang + 0.33,
    landing,
    eye: driverSeat.eye,
    parking: driverOptics.parking,
    range: performanceRange,
    authority: authority(model),
  },
  mainLane,
  passingLane,
  mph,
  goods,
  label: chapter.label,
}
writeFileSync(
  statSync(file, { throwIfNoEntry: false })?.isDirectory()
    ? join(file, 'route.json')
    : file,
  JSON.stringify(route),
)
