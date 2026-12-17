import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import {
  compass,
  highwayProjection,
  streetProjection,
  registrationAt,
} from '../src/routePosition.js'
import { sunPosition, horizonSampler, ridgeLight } from '../src/dayArc.js'
import { valleyLight } from '../src/valleyLight.js'
import { registeredRoute } from './registeredRoute.mjs'
import { align } from '../src/alignment.js'
import road from '../src/data/road.json' with { type: 'json' }
import route from '../src/builder/bigSur.json' with { type: 'json' }
import atlas from '../src/data/coastal.json' with { type: 'json' }
import refined from '../src/data/refined.json' with { type: 'json' }
import registration from '../src/data/registration.json' with { type: 'json' }
const near = (a, b, t = 1e-6) => assert(Math.abs(a - b) < t, a + ' != ' + b)
for (const id of ['sm', 'creek', 'sf']) {
  const { geo } = JSON.parse(
    readFileSync('src/builder/districts/' + id + '.json'),
  )
  const { lat, lon } = streetProjection(geo, { x: 0, z: 0 })
  assert(lat > 33 && lat < 39 && lon > -123 && lon < -118)
  const toMap = (theta) => ({
    x: 100 * Math.sin(((theta + geo.rotation) * Math.PI) / 180),
    z: -100 * Math.cos(((theta + geo.rotation) * Math.PI) / 180),
  })
  const n = streetProjection(geo, toMap(0)),
    e = streetProjection(geo, toMap(90))
  near(n.lon, lon)
  near(e.lat, lat)
  near((n.lat - lat) * 111320, 100, 0.01)
  near((e.lon - lon) * 111320 * Math.cos((lat * Math.PI) / 180), 100, 0.01)
  for (const hour of [6, 9, 12, 15, 18]) {
    const sun = sunPosition({}, hour, lat, geo.rotation)
    near(Math.hypot(sun.x, sun.y, sun.z), 1)
    if (hour % 6 === 0) near(compass(sun.x, sun.z, geo.rotation), hour * 15)
  }
}
const horizon = horizonSampler(
  atlas,
  inflateSync(readFileSync('src/assets/distance.bin')),
)
assert.throws(() => horizonSampler(atlas, []))
const routePoints = align(road.points, refined)
const gps = highwayProjection(routePoints, route.tie, registration.offsets)
for (let s = 0; s <= atlas.length; s += 200) {
  near(horizon(s, Math.PI), horizon(s, -Math.PI))
  near(horizon(s, 0), horizon(s, 2 * Math.PI))
  assert(Number.isFinite(horizon(s, 0)))
}
near(ridgeLight({ y: 0.06 }, 0), 1)
near(ridgeLight({ y: 0.08 }, 0.21), 0)
near(ridgeLight({ y: 0.41 }, 0.24), 1)
const bank = (x, z) => Math.max(0, x - 155) * 0.8
const a = valleyLight([160, 0, 80], 0, 0, bank)
const b = valleyLight([160, 0, 80], 160, 0, bank)
assert.deepEqual(a, b)
assert(a[0] > 150 && a[1] === 0 && a[2] === 0 && a[3] > 0)
assert.deepEqual(
  valleyLight([0, 0, 0], 0, 0, () => undefined),
  new Uint8Array(4),
)
const trace = registeredRoute()
let j = 1
for (const [x, z, s, lat, lon] of trace) {
  while (routePoints[j][3] < s) j++
  const [dx, dz] = registrationAt(registration.offsets, s)
  const mark = gps({ x: x - dx, z: z - dz, s })
  near(mark.lat, lat)
  near(mark.lon, lon)
  if (s >= 14000 && s <= 18400) {
    near(lat, 34.011 - (z - dz) / 111100, 0.00006)
    near(lon, -118.497 + (x - dx) / 90600, 0.00006)
  }
}
const shifted = highwayProjection(
  [
    [0, 0, 0, 0],
    [200, 0, 0, 200],
  ],
  [0, 0],
  [
    [0, 0, 0],
    [200, 80, -60],
  ],
)
near(shifted({ x: 100, z: 0, s: 100 }).lat, 30 / 110980)
near(shifted({ x: 100, z: 0, s: 100 }).lon, 140 / 111320)
console.log(
  'Solar orientation in 3 districts, DEM wrap, terrain edge continuity, shifted survey and',
  trace.length,
  'registered vertices passed',
)
