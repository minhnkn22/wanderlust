import assert from 'node:assert/strict'
import { gzipSync } from 'node:zlib'
import { align } from '../src/alignment.js'
import { routeContext } from '../src/roadContext.js'
import pack from '../src/data/townStreets.json' with { type: 'json' }
import plan from '../src/data/road.json' with { type: 'json' }
import book from '../src/data/roadbook.json' with { type: 'json' }
import refined from '../src/data/refined.json' with { type: 'json' }
import styles from '../src/builder/roadFronts.json' with { type: 'json' }

const points = align(plan.points, refined)
const source = routeContext(book, points.at(-1)[3])
const named = new Set(Object.values(styles.streets).flat())
function anchor(s) {
  let left = 0,
    right = points.length - 1
  while (left + 1 < right) {
    const k = (left + right) >> 1
    if (points[k][3] <= s) left = k
    else right = k
  }
  const a = points[left],
    b = points[right],
    t = (s - a[3]) / (b[3] - a[3])
  assert.ok(t >= 0 && t <= 1)
  return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]
}

// Independent test against the in-game unsmoothed route. This detects
// geographic registration offsets leaking back into a world-space anchor.
function check(rows, project = anchor) {
  const seen = new Set()
  let last = -Infinity,
    legs = 0,
    split = 0,
    minimum = Infinity
  for (const { id, x, z, s, street, cross, arms } of [...rows].sort(
    (a, b) => a.s - b.s,
  )) {
    assert.ok(!seen.has(id) && id && Number.isFinite(x + z + s))
    seen.add(id)
    assert.ok(s - last >= 39 - 0.01, id)
    last = s
    const [X, Z] = project(s)
    assert.ok(Math.hypot(x - X, z - Z) < 0.018, id)
    const span = source.road(s)
    assert.ok(
      named.has(street) && span[3] === street && span[1] !== 'motorway',
      id,
    )
    assert.ok(arms.length === 1 || arms.length === 2)
    assert.equal(arms[0].name, cross)
    if (arms.length === 2)
      assert.ok(Math.cos(arms[0].angle - arms[1].angle) < 0.361, id)
    for (const a of arms) {
      assert.ok(Math.abs(a.angle) <= Math.PI + 0.00001)
      assert.ok(a.name.trim().length && a.name !== street)
      assert.ok(
        a.width >= 6 && a.width <= 16 && a.length >= 22 && a.length <= 80,
      )
      if (a.median !== undefined) {
        assert.ok(a.median === true && a.width >= 12.6)
        split++
      }
      // A projected side street must diverge from both directions of the
      // through route, including approaches where the highway turns.
      for (let k = 20; k <= a.length; k += 20) {
        const u = x - k * Math.sin(a.angle),
          v = z - k * Math.cos(a.angle)
        let gap = Infinity
        for (let q = s - 90; q <= s + 90; q += 2) {
          const [px, pz] = project(q)
          gap = Math.min(gap, Math.hypot(u - px, v - pz))
        }
        assert.ok(gap > 12, id + ' ' + a.name + ' follows the highway')
        minimum = Math.min(gap, minimum)
      }
      legs++
    }
  }
  return { crossings: seen.size, legs, split, minimum }
}
assert.equal(pack.version, 1)
const rows = pack.crossings
const result = check(rows)
assert.deepEqual(result, check(rows.toReversed()))
for (const [s, name] of [
  [75228, 'West Robert Avenue'],
  [220813, 'West Ocean Avenue'],
  [270659, '10th Street'],
  [296375, 'San Luis Avenue'],
  [600378, 'Otis Street'],
  [714989, 'Rivera Street'],
]) {
  assert.ok(
    rows.some(
      (x) => Math.abs(x.s - s) < 1 && x.arms.some((a) => a.name === name),
    ),
    name,
  )
}
const corner = rows.find((x) => x.id === 'cross-220813')
assert.ok(
  corner.arms.some(
    (a) => a.name === 'South H Street' && Math.cos(a.angle) < -0.99,
  ),
)
assert.ok(
  corner.arms.some(
    (a) => a.name === 'West Ocean Avenue' && Math.sin(a.angle) > 0.99,
  ),
)
const shifted = rows.map((x) => ({ ...x, x: x.x + 250, z: x.z - 713 }))
const moved = check(shifted, (s) => {
  const [x, z] = anchor(s)
  return [x + 250, z - 713]
})
assert.ok(Math.abs(result.minimum - moved.minimum) < 1e-6)
assert.throws(() => check([corner, ...rows]))
assert.throws(() => check(shifted))
assert.throws(() =>
  check([{ ...corner, arms: [{ ...corner.arms[0], angle: -Math.PI / 2 }] }]),
)
console.log({ ...result, gzip: gzipSync(JSON.stringify(pack)).length })
