import assert from 'node:assert/strict'
import { ridge } from '../src/highland.js'
import { nearestVista, scenicGround } from '../src/stops.js'
import {
  blockedLodge,
  compileLodges,
  lodgeAt,
  lodgeFloor,
  lodgeInside,
  lodgePlan,
  lodgePoint,
  lodges,
  nearestPad,
  nearestLodge,
} from '../src/lodges.js'
import { nearestStop } from '../src/serviceLayout.js'
import content from '../src/builder/motorLodges.json' with { type: 'json' }
import road from '../src/data/road.json' with { type: 'json' }

const reverse = content.sites.toReversed()
assert.deepEqual(compileLodges({ ...content, sites: reverse }), lodges)
assert.throws(() =>
  compileLodges({ ...content, sites: [...reverse, reverse[0]] }),
)
const moved = structuredClone(content)
moved.sites[0][2] += 6
assert.equal(compileLodges(moved)[0].s, lodges[0].s + 6)
const rows = []
let sum = 0
for (const [x, z] of road.points) {
  if (rows.length) sum += Math.hypot(x - rows.at(-1).x, z - rows.at(-1).z)
  rows.push({ x, z, s: sum })
}
const pos = (s) => {
  const i = rows.findIndex((r) => r.s >= s),
    a = rows[i - 1],
    b = rows[i]
  const t = (s - a.s) / (b.s - a.s)
  return {
    s,
    x: a.x + (b.x - a.x) * t,
    z: a.z + (b.z - a.z) * t,
    angle: Math.atan2(a.x - b.x, a.z - b.z),
  }
}
let prev = 0,
  checks = 0
for (const { s } of lodges) {
  assert.ok(s - prev < 45000 && s > prev && sum - s > 600)
  prev = s
  assert.ok(Math.abs(s - nearestStop(s)) > 2000)
  assert.equal(nearestPad(s), s)
  assert.equal(nearestLodge(s).s, s)
  assert.ok(!nearestVista(s, 140) && !scenicGround(s))
  const start = pos(s - 42),
    end = pos(s + 42)
  assert.ok(Math.hypot(end.x - start.x, end.z - start.z) > 83.998)
  for (let t = s - 28; t <= s + 28; t += 2) {
    assert.ok(
      !ridge.bridge(t) &&
        !ridge.guard(t, 1) &&
        Math.abs(ridge.grade(t)) < 0.001,
    )
    if (ridge.active(t)) assert.ok(ridge.bay(t, 1))
  }
  const a = pos(s)
  for (const v of [0, 5]) {
    let last = 0
    for (let k = 0; k <= 400; k++) {
      const x = 8 + k * 0.025
      const level = lodgeFloor({ ...lodgePoint(a, [x, v]), s: s - v }, pos)
      assert.ok(Math.abs(last - level) <= 0.005)
      last = level
    }
    assert.equal(last, 0.05)
  }
  const path = [
    [8, 0],
    lodgePlan.entry,
    lodgePlan.desk,
    lodgePlan.entry,
    lodgePlan.room,
    lodgePlan.bed,
    lodgePlan.room,
    [8, 5],
    [8, 0],
  ]
  for (let i = 1; i < path.length; i++) {
    const [x, z] = path[i - 1],
      [u, v] = path[i]
    for (let j = 0; j <= 36; j++) {
      const t = j / 36,
        V = z + t * (v - z),
        p = { ...lodgePoint(a, [x + t * (u - x), V]), s: s - V }
      assert.equal(blockedLodge(p.x, p.z, p.s, 0.36, pos), false)
      assert.ok(Number.isFinite(lodgeFloor(p, pos)))
      checks++
    }
  }
  for (const k of ['desk', 'bed']) {
    const t = lodgePlan[k],
      p = { ...lodgePoint(a, t), s: s - t[1] }
    assert.ok(lodgeInside(p, pos))
    assert.equal(lodgeAt(p, a), k)
  }
  for (const t of [
    lodgePlan.counter,
    lodgePlan.mattress,
    lodgePlan.pylon,
    [15, 2.5],
    [16, -5],
    [17, 10],
    [21.7, 0],
  ]) {
    const p = lodgePoint(a, t)
    assert.ok(blockedLodge(p.x, p.z, s - t[1], 0.26, pos))
  }
  for (const x of [7, 8, 9, 10]) {
    const p = lodgePoint(a, [x, 0])
    assert.ok(!blockedLodge(p.x, p.z, s, 1.22, pos))
  }
  assert.ok(!lodgeInside({ ...a, s: s + 1234 }, pos))
}
assert.ok(sum - prev < 45000)
console.log({ lodges: lodges.length, checks })
