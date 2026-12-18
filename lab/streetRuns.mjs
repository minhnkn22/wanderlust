// Street runs: the terraced frontage kit repeated along a street as data.
// No DOM, Vite or renderer. See lab/cityBuildout.md.
import { readFileSync } from 'node:fs'
import assert from 'node:assert/strict'
import { compile } from '../src/builder/compile.js'
import { districtGrade } from '../src/districtGrade.js'
const read = (key) =>
  JSON.parse(readFileSync(new URL('../src/' + key + '.json', import.meta.url), 'utf8'))
const spec = read('builder/districts/sf'),
  region = read('builder/regions/california'),
  data = read('data/sf')
const make = (s) => compile(s, region, data, 700000)
const plan = make(spec)
const hotel = plan.venues.find((v) => v.terrace)
const runs = plan.terraces.filter((v) => v.run)
assert.equal(plan.terraces[0], hotel)
assert.equal(runs.length, spec.streetRuns.length)
assert.ok(runs.length >= 4 && new Set(runs.map((r) => r.id)).size === runs.length)
assert.ok(runs.some((r) => r.facing < 0) && runs.some((r) => r.facing > 0))
const { height } = plan.grade

// The old lot keeps its authored grade, level lobby and threshold.
const before = make({ ...spec, streetRuns: undefined }).grade.height
for (const [dx, dz] of [[0, 0], [4, 0], [8, 3], [0.5, 2], [-2, 0], [-8, 1], [-3.35, 15]])
  assert.ok(
    Math.abs(height(hotel.x + dx, hotel.z + dz) - before(hotel.x + dx, hotel.z + dz)) < 0.002,
    'hotel surface moved at ' + [dx, dz],
  )
assert.equal(height(hotel.counter.x, hotel.counter.z), height(hotel.x, hotel.z))

// Every run: one level across the street between the two building lines,
// a fitted grade, and no step where it meets its neighbours.
const axis = (v) => v.x - (v.facing ?? 1) * v.terrace.axis
let steepest = 0
for (const v of runs) {
  const { span, grade, curb, axis: reach } = v.terrace
  assert.ok(Number.isFinite(grade) && Math.abs(grade) < 0.15, v.id + ' grade')
  steepest = Math.max(steepest, Math.abs(grade))
  for (let d = -span + 0.5; d < span; d += 1.5) {
    const z = v.z + d,
      road = height(axis(v), z)
    for (const u of [0.2, curb, reach, reach + 4, 2 * reach - 2.5])
      assert.ok(
        Math.abs(height(v.x - v.facing * u, z) - road) < 0.02,
        `${v.id} cross-fall ${u} m from the facade at ${d}`,
      )
  }
  for (const end of [-span, span]) {
    const z = v.z + end
    assert.ok(
      Math.abs(height(axis(v), z + 0.4) - height(axis(v), z - 0.4)) < 0.4 * 2 * 0.16,
      v.id + ' step at the end of the run',
    )
  }
}
// The hotel's run and the three below it form one profile down to Powell.
const chain = [hotel, ...runs.filter((v) => v.facing > 0 && Math.abs(axis(v) - axis(hotel)) < 1.5)]
for (let z = hotel.z + hotel.terrace.span - 1; z > -390; z -= 1)
  assert.ok(height(axis(hotel), z - 1) < height(axis(hotel), z) + 0.001, 'Bush Street dips at ' + z)
assert.ok(chain.length >= 3)

// Fronts stay off every lot, every other run and every mapped road.
const fail = (change, pattern) =>
  assert.throws(() => make({ ...spec, streetRuns: change(structuredClone(spec.streetRuns)) }), pattern)
fail((r) => [...r, r[0]], /street run id/)
fail((r) => ((r[0].facing = 0), r), /frame/)
fail((r) => ((r[0].fronts[0][0] = 'awning'), r), /fronts/)
fail((r) => ((r[0].fronts[1][1] -= 1), r), /fronts/)
fail((r) => ((r[0].bays = [0, 3]), r), /kerb furniture/)
fail((r) => ((r[0].front = [hotel.x, hotel.z]), r), /overlaps/)
fail((r) => ((r[0].front = [r[0].front[0], -254]), r), /overlaps/)
fail((r) => ((r.find((q) => q.facing < 0).grade = 0.11), r), /disagree/)
// A flat district has no relief to fit a run to.
const flat = read('builder/districts/sm')
assert.throws(
  () => compile({ ...flat, streetRuns: [] }, region, read('data/sm'), 700000),
  /street runs/,
)

// Reordered data builds the same street to within the seam tolerance.
const reversed = make({ ...spec, streetRuns: [...spec.streetRuns].reverse() }).grade.height
for (const v of runs)
  for (const d of [-v.terrace.span + 1, 0, v.terrace.span - 1])
    assert.ok(Math.abs(reversed(axis(v), v.z + d) - height(axis(v), v.z + d)) < 0.02, v.id + ' depends on order')

// A moved fixture: another street, the opposite slope, no venue at all.
const hill = {
  grid: [0, 0, 8, 12, 32],
  rise: [0, 12],
  fade: [330, 350],
  samples: Array.from({ length: 12 }, (_, j) =>
    Array.from({ length: 8 }, (_, i) => 900 - 22 * j + 9 * i),
  ),
}
const pair = [1, -1].map((facing) => ({
  id: facing > 0 ? 'east' : 'west',
  run: true,
  facing,
  x: 100 + facing * 9.5,
  z: 150,
  terrace: { axis: 9.5, curb: 3.6, span: 24, fronts: [], trees: [], bays: [] },
}))
const next = { ...pair[0], id: 'east-2', z: 198 }
const moved = districtGrade(hill, [], [], [...pair, next])
assert.equal(moved.streets.length, 3)
assert.ok(moved.streets.every((s) => s.grade < -0.05 && s.grade > -0.09))
for (let z = 128; z < 220; z += 4) {
  const road = moved.height(100, z)
  if (z < 174)
    for (const x of [91, 96, 104, 109])
      assert.ok(Math.abs(moved.height(x, z) - road) < 0.02, 'moved cross-fall')
  assert.ok(moved.height(100, z + 4) < road, 'moved street should fall with z')
}
assert.ok(Math.abs(moved.height(100, 173.9) - moved.height(100, 174.1)) < 0.03)
// Without runs the same hill keeps its cross-fall.
assert.ok(Math.abs(districtGrade(hill, []).height(91, 150) - districtGrade(hill, []).height(109, 150)) > 0.4)
console.log(
  `${runs.length} street runs, both facings, steepest fitted grade ${(steepest * 100).toFixed(1)}%, hotel surface unchanged, moved and reordered fixtures passed`,
)
