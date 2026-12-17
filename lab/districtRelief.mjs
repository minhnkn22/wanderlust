import assert from 'node:assert/strict'
import { compile } from '../src/builder/compile.js'
import region from '../src/builder/regions/california.json' with { type: 'json' }
import city from '../src/builder/districts/sf.json' with { type: 'json' }
import king from '../src/builder/districts/king.json' with { type: 'json' }
import map from '../src/data/sf.json' with { type: 'json' }
import { districtGrade } from '../src/districtGrade.js'
import { chargeCourt, excursionExit } from '../src/chargeCourt.js'
import { cliffCover } from '../src/cliffAccess.js'
import { along, length } from '../src/drivePath.js'
import { worldAt } from '../src/boarding.js'
import { bay } from '../src/bayRoute.js'
const plan = compile(city, region, map, length)
const hotel = plan.venues.find((q) => q.id === 'golden-gate')
const { height } = plan.grade
assert.equal(height(...city.gateway.center), 0)
const y = height(hotel.x, hotel.z)
assert(y > 40 && y < 60)
assert.equal(height(hotel.counter.x, hotel.counter.z), y)
assert(height(630, 330) - height(630, 185) > 25)
assert(height(2081, -686) < y - 15)
const grid = structuredClone(city.relief)
grid.grid[0] += 400
grid.rise = grid.rise.map((u) => u + 400)
const second = districtGrade(grid, [])
assert.equal(
  second.height(1030, 330),
  districtGrade(city.relief, []).height(630, 330),
)
const flatCrossing = {
  grid: [0, 0, 6, 6, 32],
  rise: [0, 12],
  fade: [146, 160],
  samples: Array.from({ length: 6 }, () => [0, 32, 64, 96, 128, 160]),
}
const street = [9, [20, 64, 64, 64, 90, 64], 0, 0]
const arm = [8, [64, 64, 64, 104], 0, 0]
const crossing = districtGrade(flatCrossing, [], [street, arm])
assert(Math.abs(crossing.height(66, 64) - 6.4) < 0.001)
assert(Math.abs(crossing.height(90, 64) - 9) < 0.001)
assert(
  Math.abs(
    districtGrade(flatCrossing, [], [street, [...arm.slice(0, 3), 1]]).height(
      66,
      64,
    ) - 6.6,
  ) < 0.001,
)
assert.throws(() =>
  compile(
    { ...city, suspension: { ...city.suspension, sideSpan: 1000 } },
    region,
    map,
    length,
  ),
)
assert.throws(() => districtGrade({ ...grid, samples: [] }, []))
for (const station of [532510, 532790, 533000, 533270]) {
  for (const d of [-50, -16, 16, 50]) {
    const q = worldAt(along(station), d, 0)
    assert(!cliffCover(q.x, q.z))
  }
}
assert(
  bay.road.some(
    ([x, z]) => cliffCover(x + bay.anchor.x, z + bay.anchor.z)?.weight > 0.8,
  ),
)
for (const e of [
  king.excursion,
  { ...king.excursion, first: [33, -19], stalls: 4, pitch: 3.2 },
]) {
  const court = chargeCourt(e, king.station, length)
  assert.equal(court.bays.length, e.stalls)
  for (const b of court.bays)
    assert.equal(court.near({ x: b.x + 3.4, z: b.z }), b)
  assert.equal(court.near({ x: 42, z: 225 }), null)
}
assert.throws(() =>
  chargeCourt({ ...king.excursion, stalls: -1 }, king.station, length),
)
assert.equal(excursionExit(king), 532724)
assert.equal(excursionExit(king, { s: 600000 }), 532724)
assert.equal(excursionExit(king, { s: 270000 }), king.station)
console.log(
  'Level Bush Street lobby, hill gradients, Peninsula cut and two charging court layouts passed',
)

// The same frontage translated and reversed on a different grade.
for (const [shift, slope] of [
  [0, hotel.terrace.grade],
  [-104, -0.065],
]) {
  const v = {
    ...hotel,
    x: hotel.x + shift,
    footprint: { ...hotel.footprint, x: hotel.footprint.x + shift },
    terrace: { ...hotel.terrace, grade: slope },
  }
  const g = districtGrade(city.relief, [v], map.roads)
  const base = g.height(v.x, v.z)
  for (let d = -20; d <= 20; d += 0.25) {
    for (const u of [2, 4.7, 9, 12.5]) {
      assert(Math.abs(g.height(v.x - u, v.z + d) - base - slope * d) < 1e-7)
    }
    if (Math.abs(d) <= 8) assert.equal(g.height(v.x + 4, v.z + d), base)
  }
}
const broken = structuredClone(city)
broken.lots.find((v) => v.terrace).terrace.grade = 1
assert.throws(() => compile(broken, region, map, length), /terraced frontage/)
const { streetContact } = await import('../src/streetContact.js')
const sample = streetContact(
  { height: () => 3 },
  [{ footprint: { x: -1, z: -4, w: 0.1, d: 0.1 } }],
  [
    new Float32Array([-8, 3, -8, 8, 3, -8, -8, 3, 8]),
    new Float32Array([
      -8, 5, -8, 8, 6, -8, -8, 4, 8, -8, 100, -8, -8, 100, -8, -8, 100, -8,
    ]),
  ],
)
assert.equal(sample(-1, -4), 3)
assert.equal(sample(0, -4), 5.25)
assert.equal(sample(-4, 0), 4.75)
assert.equal(sample(0, 0), 5)
assert.equal(sample(4, 4), 3)
console.log(
  'Moved, reversed incline, floor isolation and pavement triangle contact passed',
)
const { parkingPath, parkedIn, stepParking } = await import('../src/parking.js')
for (const offset of [0, -89]) {
  const v = {
    ...hotel,
    x: hotel.x + offset,
    parking: [hotel.parking[0] + offset, hotel.parking[1], 0],
  }
  const pose = { x: v.x - v.terrace.axis + 1.45, z: v.z, angle: 0, speed: 0 }
  const enter = parkingPath(v, pose)
  const signs = new Set()
  for (let i = 0; i < 600; i++) {
    if (stepParking(enter, pose, 0.025, () => true) === 'done') break
    signs.add(Math.sign(pose.speed))
  }
  assert.deepEqual([...signs], [1, 0, -1])
  assert(parkedIn(v, pose))
  const depart = parkingPath(v, pose, true)
  for (let i = 0; i < 600; i++) {
    if (stepParking(depart, pose, 0.025, () => true) === 'done') break
    assert(pose.speed >= 0)
  }
  assert(!parkedIn(v, pose))
  assert(Math.abs(pose.x - v.x + v.terrace.axis - 1.45) < 0.001)
  assert.equal(pose.angle, 0)
}
console.log('Two parallel bays, gear change and forward departure passed')
