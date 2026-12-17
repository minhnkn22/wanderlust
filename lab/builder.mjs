import { placed } from '../src/builder/roomFrame.js'
// No DOM, Vite or renderer. Run in CI and before publishing a district pack.
import { readFileSync, readdirSync } from 'node:fs'
import assert from 'node:assert/strict'
import { compile } from '../src/builder/compile.js'
const src = new URL('../src/', import.meta.url)
const read = (key) =>
  JSON.parse(readFileSync(new URL(key + '.json', src), 'utf8'))
const { points } = read('data/road')
const length = points.reduce(
  (acc, [x, z], i) =>
    i ? acc + Math.hypot(x - points[i - 1][0], z - points[i - 1][1]) : 0,
  0,
)
const aliases = new Set(),
  endpoints = []
for (const file of readdirSync(new URL('builder/districts/', src)).filter((f) =>
  f.endsWith('.json'),
)) {
  const name = file.slice(0, -5)
  const spec = read('builder/districts/' + name)
  assert.equal(spec.id, name)
  const region = read('builder/regions/' + spec.region)
  const data = read('data/' + name)
  const make = (s) => compile(s, region, data, length)
  const plan = make(spec)
  if (spec.avenues) {
    const a = spec.avenues,
      n = a.intersections[0]
    assert.throws(
      () => make({ ...spec, avenues: { ...a, intersections: [n, n] } }),
      /intersection IDs/,
    )
    assert.throws(
      () =>
        make({
          ...spec,
          avenues: { ...a, intersections: [{ ...n, widths: [0, 20] }] },
        }),
      /intersection frame/,
    )
    assert.throws(
      () => make({ ...spec, avenues: { ...a, routes: [[0, 0, 5, 0]] } }),
      /traffic routes/,
    )
  }
  if (plan.station === 0 || plan.station === length)
    endpoints.push(plan.station)
  const reversed = make({ ...spec, lots: [...spec.lots].reverse() })
  if (plan.street) {
    const t = plan.street
    assert.deepEqual(t.furniture, reversed.street.furniture)
    assert.deepEqual(t.patios, reversed.street.patios)
    assert(t.paths.length > 0)
    for (const { start, end } of t.paths)
      for (let z = start + 0.2; z < end; z += 0.25) {
        const at = t.path(z)
        assert(at.y > 0 && at.x > t.section(z).edge)
      }
    for (const a of t.patios)
      for (const seat of a.seats) {
        assert.deepEqual(plan.chair(seat.x - 0.8, seat.z), seat)
        assert(Math.abs(a.y - t.ground(seat.x, seat.z)) < 0.009)
      }
    assert(t.ground(t.across.edge + 1, t.crossing) < 0.03)
    for (const item of t.furniture) assert(Math.abs(t.crossing - item.z) > 3.7)
  }
  for (const v of plan.venues) {
    assert.deepEqual(
      reversed.venues.find((o) => o.uid === v.uid),
      v,
      'lot ordering changed ' + v.uid,
    )
    assert.equal(plan.locate(v.door.x, v.door.z).inside, false)
    assert.equal(
      plan.locate(...Object.values(placed(v, 0.1, 0))).venue.uid,
      v.uid,
    )
    assert.equal(plan.locate(...Object.values(placed(v, 6.9, 0))).counter, true)
    assert.equal(plan.blocksCar(...Object.values(placed(v, 1, 0)), 1.09), true)
    for (const b of v.planters) {
      assert(Math.abs(b.z - v.z) + b.d < v.footprint.d)
      assert(Math.abs(b.z - v.z) - b.d > plan.shell.opening / 2)
      assert(b.x + b.w < v.x)
      for (const table of plan.street?.patios || [])
        for (const chair of table.seats)
          assert(
            Math.abs(chair.z - b.z) > b.d + 0.27 ||
              Math.abs(chair.x - b.x) > b.w + 0.27,
          )
    }
    for (const seat of v.seats)
      assert.deepEqual(plan.chair(seat.x, seat.z), seat)
    for (const [i, x] of (v.room.boards || []).entries())
      assert.equal(plan.locate(v.offset + x, v.z + 4.2).board, v.choices[i])
    if (v.legacyStop) {
      assert(!aliases.has(v.legacyStop))
      aliases.add(v.legacyStop)
    }
  }
  console.log(
    plan.name,
    plan.venues.length,
    'venues',
    data.roads.length,
    'road lines',
    data.blocks.length,
    'source building features',
  )
}
assert.deepEqual(
  endpoints.sort((a, b) => a - b),
  [0, length],
)
// Model a new block on a straight street with a shifted, renamed cafe.
// No live map or place-specific branch needed.
const data = {
  roads: [[8, [0, -100, 0, 100]]],
  labels: [['Test road', [0, -100, 0, 100]]],
  entry: [0, 0],
  blocks: [],
  sand: [],
  grass: [],
  wood: [],
  sea: [],
  pier: [],
}
const spec = {
  ...read('builder/districts/creek'),
  id: 'fixture',
  locals: [
    {
      id: 'pia',
      name: 'Pia',
      tip: 'Try the tea.',
      schedule: [
        { from: 540, until: 650, at: 'tea', seat: 2, line: 'A morning cup.' },
      ],
    },
  ],
  junction: null,
  street: null,
  approach: null,
  horizon: null,
  gardenSites: [],
  lots: [
    {
      id: 'cove',
      kind: 'hotel',
      name: 'Test House',
      staff: 'Lou',
      front: [24, 39],
      levels: 3,
      palette: 'moss',
    },
    {
      id: 'tea',
      kind: 'cafe',
      name: 'Test Café',
      staff: 'Ash',
      front: [24, 23],
      levels: 1,
      palette: 'lagoon',
      tables: [18],
    },
  ],
}
const make = (s) => compile(s, read('builder/regions/california'), data, length)
const cafe = make(spec).venues[1]
assert.equal(cafe.ends[1].covered, 4)
assert.equal(cafe.seats.length, 4)
const moved = structuredClone(spec)
moved.lots[1].front = [19, -36]
const plan = make(moved)
assert.equal(plan.locate(30, 23), null)
assert.equal(plan.locate(25, -36).venue.uid, cafe.uid)
assert.equal(plan.venues[1].ends[1].covered, 0)
assert.equal(plan.chair(23, -32.2).x, 23)
assert.equal(plan.venues[1].seed, cafe.seed)
assert.equal(plan.venues[1].counter.x, cafe.counter.x - 5)
for (const [patch, reason] of [
  [{ front: [19, 38] }, /overlapping/],
  [{ front: [3, 23] }, /road through/],
  [{ id: 'cove' }, /duplicate/],
  [{ palette: 'missing' }, /palette/],
  [{ kind: 'missing' }, /invalid room/],
  [{ tables: [17, 18] }, /table clearance/],
]) {
  const bad = structuredClone(spec)
  Object.assign(bad.lots[1], patch)
  assert.throws(() => make(bad), reason)
}
assert.throws(() => make({ ...spec, spawn: [26, 24] }), /blocked spawn/)
assert.throws(() => make({ ...spec, version: 2 }), /version/)
console.log('District authoring checks passed')

const streets = { ...spec, street: { start: 10, end: 49, crossing: 15 } }
const driveways = {
  ...data,
  roads: [
    [10, [0, 0, 2, 70]],
    [5, [1, 31, 19, 31]],
  ],
}
const layout = compile(
  streets,
  read('builder/regions/california'),
  driveways,
  length,
)
assert.equal(layout.street.ground(10, 31), 0)
assert.equal(layout.street.paths.length, 2)
assert(layout.street.patios.length > 0)
assert.throws(
  () =>
    make({
      ...streets,
      approach: { from: 12, hour: 6, stop: 'missing', title: 'Test' },
    }),
  /approach/,
)
console.log('Curved street, dropped curb, driveway and patio checks passed')
