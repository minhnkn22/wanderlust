import assert from 'node:assert/strict'
import { ridge, corridor } from '../src/highland.js'
import { roadBed } from '../src/roadSurvey.js'
import { nearestStop } from '../src/serviceLayout.js'
import { nearestVista } from '../src/stops.js'
import { trafficStep, resetFlow, mainLane } from '../src/traffic.js'
import config from '../src/builder/bigSur.json' with { type: 'json' }
import survey from '../src/data/highland.json' with { type: 'json' }
import spec from '../src/builder/districts/sm.json' with { type: 'json' }
import data from '../src/data/sm.json' with { type: 'json' }
import { townPath } from '../src/townDrive.js'
import tour from '../src/builder/pacific.json' with { type: 'json' }
import region from '../src/builder/regions/california.json' with { type: 'json' }
import { bill } from '../src/cafe.js'
const [start, end] = config.span
let maxHeight = 0,
  maxSlope = 0
for (let s = start; s <= end; s += 2) {
  const h = ridge.height(s),
    slope = Math.abs(ridge.grade(s))
  maxHeight = Math.max(maxHeight, h)
  maxSlope = Math.max(maxSlope, slope)
  assert.ok(Number.isFinite(h) && h >= 0 && slope < 0.07001)
  assert.ok(ridge.centre(s) + 1.2 < ridge.width(s))
  if (Math.abs(nearestStop(s) - s) < 15 || nearestVista(s, 15))
    assert.ok(slope < 0.001)
}
// A detail boundary must meet the surrounding surveyed road. Reject the
// former sea-level ditch on both ends and check either side of each join.
for (const [edge, expected] of [
  [start, survey.profile[0]],
  [end, survey.profile.at(-1)],
]) {
  assert.ok(Math.abs(ridge.height(edge) - expected) < 5)
  for (let t = -900; t < 900; t += 2) {
    const here = edge + t,
      h = ridge.height(here)
    assert(h > 4 && Math.abs(h - ridge.height(here + 2)) <= 0.140001)
  }
}
assert.ok(ridge.height(end - 500) > 45)
// Independent section with a known six metre difference between datasets.
const joined = roadBed(
  { spacing: 40, length: 4000, profile: Array(101).fill(42) },
  [],
  () => false,
  {
    start: 1000,
    end: 3000,
    blend: 400,
    step: 20,
    heights: Array(101).fill(27),
  },
)
assert.deepEqual(
  [800, 1200, 2200, 2800, 3200].map(joined),
  [21, 24, 27, 24, 21],
)
assert.ok(maxHeight > 200)
assert.equal(ridge.width(15330), 6.38)
assert.equal(ridge.height(15330), 0)
for (const [a, b] of survey.bridges) {
  assert.ok(b > a && a >= start && b < end)
  assert.deepEqual(ridge.bridge((a + b) / 2), [a, b])
}
for (const [s, side] of survey.access) assert.ok(ridge.entrance(s, side))
for (const [key, grid] of Object.entries(survey.tiles)) {
  assert.equal(grid.length, 256)
  const [i, j] = key.split(':').map(Number)
  assert.equal(ridge.baseTerrain(i * 320, j * 320), grid[0] >> 1)
  const [u, v] = ridge.textureFrame(i * 320, j * 320)
  assert.ok(u > 0 && v > 0 && u < 1 && v < 1)
}
const moved = corridor(
  { ...config, id: 'fixture', span: [9000, 11000], lane: 3.8 },
  {
    version: 1,
    id: 'fixture',
    step: 20,
    tiles: {},
    profile: Array(101).fill(24),
    bridges: [[9950, 10050]],
    access: [[9700, -1]],
    buildings: [],
  },
  () => Infinity,
  () => null,
)
assert.equal(moved.height(10000), 24)
assert.ok(Math.abs(moved.centre(10000) - 1.97) < 1e-8)
assert.ok(moved.guard(10000, 1) && !moved.guard(9700, -1))
assert.equal(moved.height(config.preview), 0)
for (const sign of [-1, 1]) {
  const cars = [12, 20].map((desired, i) => {
    const a = { desired, single: true, noPass: true, sign }
    resetFlow(a, config.preview - i * 26 * sign, 12)
    return a
  })
  for (let k = 0; k < 500; k++) {
    trafficStep(cars, 0.04, 0)
    assert.ok((cars[0].d - cars[1].d) * sign > 7)
    assert.equal(cars[1].target, mainLane)
  }
}
const lot = (uid) => spec.lots.find((l) => spec.id + '/' + l.id === uid)
const home = lot(tour.origin),
  cafe = lot(tour.firstStop.venue)
const ticket = tour.firstStop.order.map((id) =>
  region.menus[cafe.menuId].find((row) => row.id === id),
)
assert.equal(bill(ticket, tour.firstStop.tip).total, 2013)
const lengths = []
for (const [from, goal] of [
  [home, cafe.parking],
  [cafe, data.entry],
]) {
  const [x, z, angle] = from.parking
  const path = townPath(data, { x, z, angle }, { x: goal[0], z: goal[1] })
  const end = path.at(-1)
  assert.ok(end.d > 2000 && Math.hypot(end.x - goal[0], end.z - goal[1]) < 12)
  lengths.push(Math.round(end.d))
}
console.log('Corridor checks passed', { maxHeight, maxSlope, lengths })
