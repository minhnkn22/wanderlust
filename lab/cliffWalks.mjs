import assert from 'node:assert/strict'
import { cliff as c } from '../src/cliffRoute.js'
import { pathWalks, pathPose } from '../src/cliffWalks.js'
import book from '../src/builder/cliffWalks.json' with { type: 'json' }

assert.throws(() =>
  pathWalks(c, false, [
    ['dupe', 233, 'pair'],
    ['dupe', 570, 'pair'],
  ]),
)
assert.throws(() =>
  pathWalks(c, false, [
    ['a', 233, 'pair'],
    ['b', 270, 'dog'],
  ]),
)
assert.throws(() => pathWalks(c, false, [['a', 233, 'unknown']]))
for (const low of [false, true]) {
  const walks = pathWalks(c, low)
  assert.equal(walks.length, low ? 25 : 32)
  assert.deepEqual(pathWalks(c, low, book.sites[c.id].toReversed()), walks)
  let min = Infinity,
    max = 0,
    land = Infinity,
    step = 0
  for (const row of walks) {
    let prev
    for (let i = 0; i < 632; i++) {
      const p = pathPose(c, row, i * 0.25),
        q = c.roadAt(p.x, p.z)
      min = Math.min(min, q.dist)
      max = Math.max(max, q.dist)
      land = Math.min(land, c.shore(p.x, p.z))
      assert(Math.abs(p.y - c.profile(p.d) - 0.115) < 1e-6)
      for (const seat of c.tour.seats)
        if (Math.abs(seat - p.d) < 1.6) assert(8.3 + p.u > 0.8)
      if (prev) step = Math.max(step, Math.hypot(p.x - prev.x, p.z - prev.z))
      prev = p
    }
    for (const u of [-5.1, -5.85, -6.6, -7.35]) {
      const { d } = pathPose(c, row, 5)
      const p = pathPose(c, row, 5, { d, dist: -u, u })
      assert(Math.abs(p.u - u) > 0.7)
    }
  }
  console.log({ low, count: walks.length, min, max, step, land })
  assert(min > 5 && max < 7.4 && step < 1.31 && land > 2)
}
