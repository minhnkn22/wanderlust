import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import {
  parks,
  compileParks,
  trailPlan,
  trailAt,
  distance,
  readGrid,
  gridAt,
  parkBlocked,
  vistaPose,
  parkDatum,
} from '../src/reserves.js'
import data from '../src/data/reserves.json' with { type: 'json' }
import chapter from '../src/builder/malibu.json' with { type: 'json' }
import { excursions } from '../src/stops.js'
const bytes = inflateSync(readFileSync('src/assets/reserves.bin'))
const grid = new Int16Array(
  bytes.buffer,
  bytes.byteOffset,
  bytes.byteLength / 2,
)
let cursor = 0
for (const r of parks) {
  assert.equal(cursor, r.offset)
  cursor += 3 * r.nx * r.nz
  assert.ok(excursions.some((q) => q.id === r.id && q.s === r.station))
  assert.equal(trailAt(r.station), r)
  assert.equal(parkDatum(r.station), r.base)
  const end = r.points.at(-1)
  assert.ok(!parkBlocked(r, end.x, end.z, 0.27))
  assert.ok(Math.abs(Math.hypot(...r.sea) - 1) < 0.002)
  assert.ok(Number.isFinite(vistaPose(r).angle))
  for (const [i, p] of r.points.entries()) {
    const g = gridAt(r, p.x, p.z)
    assert.ok(g && g.edge > 120)
    assert.ok(readGrid(grid, g, 2) / 10 < 3)
    assert.ok(readGrid(grid, g, 1) / 4 > 2)
    if (i) assert.ok(distance(p, r.points[i - 1]) < 20)
  }
  if (r.kind === 'inn') assert.ok(r.lodging?.name)
  if (r.kind !== 'beach' && r.kind !== 'arch') {
    const d = r.kind === 'inn' ? 9 : 3.92
    assert.ok(parkBlocked(r, end.x + d * r.sea[0], end.z + d * r.sea[1], 0.27))
  }
}
assert.equal(cursor, grid.length)
// Move a route to a new origin and heading without changing any motion code.
for (const theta of [0, 0.56, 2.7]) {
  const c = Math.cos(theta),
    s = Math.sin(theta)
  const moved = structuredClone(data.at(0))
  moved.id = 'bay'
  moved.station = 184
  moved.reserve.path = [
    [0, -26],
    [3, -45],
    [0, -58],
  ].map(([x, z]) => [81 + z * c - x * s, -30 - z * s - x * c])
  const [r] = compileParks(
    [moved],
    [{ id: 'bay', station: 184, trail: 'summit' }],
  )
  const along = () => ({ x: 81, z: -30, angle: theta })
  const out = trailPlan(r, along(), along, false)
  const back = trailPlan(r, r.points.at(-1), along, true)
  assert.deepEqual(back, out.reverse())
}
assert.throws(() => compileParks([...data, data[0]], chapter.stops))
assert.throws(() => compileParks(data, []))
assert.equal(
  compileParks(data.toReversed(), chapter.stops)[0].id,
  parks.at(-1).id,
)
console.log(
  'Survey bounds, signed coastline, trail access, return paths and moved park checks passed',
)
