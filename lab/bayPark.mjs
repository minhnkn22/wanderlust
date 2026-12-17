import { bay } from '../src/bayRoute.js'
import { cliffAt, cliffClear, cliffSeat } from '../src/cliffAccess.js'
import { regionEvidence } from './benchmarks/coverage.mjs'
import assert from 'node:assert/strict'

for (const [a, b] of bay.park.picnics) {
  for (const d of [-1, 1]) {
    const p = { x: bay.anchor.x + a, z: bay.anchor.z + b + d * 1.57 }
    assert.ok(cliffClear(cliffAt(p.x, p.z), 0.27), 'approach')
    const seat = cliffSeat(p)
    assert.ok(
      seat.picnic && Number.isFinite(seat.cam) && seat.cam === seat.angle,
    )
    assert.ok(Math.abs(seat.x - p.x) < 0.01 && (seat.z - p.z) * d < 0)
    const top = cliffAt(p.x, b + bay.anchor.z)
    assert.ok(!cliffClear(top, 0.27))
  }
}
const samples = [
  { id: 'x', title: 'A', view: ['route', 10], refs: {} },
  { id: 'y', title: 'B', view: ['route', 12], refs: { p: 'photo' } },
]
const a = regionEvidence(
  [
    [0, 'A'],
    [11, 'B'],
  ],
  40,
  samples.reverse(),
)
assert.deepEqual(
  a.map((q) => q.frames.map((f) => f.id)),
  [['x'], ['y']],
)
assert.ok(a[1].frames[0].reference)
assert.throws(() =>
  regionEvidence(
    [
      [0, 'A'],
      [0, 'B'],
    ],
    40,
    [],
  ),
)
console.log(
  'Both sides of five picnic tables, ground contacts and reordered coverage fixtures passed',
)
