import { townParking } from '../src/curbBays.js'
import { streetProjection } from '../src/routePosition.js'
import { cliff as c } from '../src/cliffRoute.js'
import { cliffAt, cliffClear, cliffStops } from '../src/cliffAccess.js'
import { launchByway, followByway, bywayNav, gate } from '../src/cliffDrive.js'
import { worldAt } from '../src/boarding.js'
import { blockAt } from '../src/blockGraph.js'
import { branchAt } from '../src/townNetwork.js'
import assert from 'node:assert/strict'
const park = townParking()
const [x, z] = c.points.light
const light = streetProjection(c.tour.geo, { x, z })
assert.ok(
  Math.abs(light.lat - 36.951) < 0.001 && Math.abs(light.lon + 122.026) < 0.001,
  JSON.stringify(light),
)
const free = (p) =>
  [-1.38, 0, 1.38].every((u) => {
    const q = worldAt(p, 0, u),
      hit = cliffAt(q.x, q.z)
    if (park.parkedBlocked(q.x, q.z, 1.02)) return false
    if (hit) return cliffClear(hit, 1.02)
    return !!(
      blockAt(q.x, q.z, -1) || branchAt(gate.approach.n.s, q.x, q.z, -1)
    )
  })
for (const q of cliffStops) {
  const hit = cliffAt(q.x, q.z)
  assert.ok(hit && cliffClear(hit, 0.28), q.name)
}
const p = {
  ...worldAt({ ...gate.approach.n, angle: gate.approach.a.angle }, 1.88, -33),
  angle: gate.approach.a.angle,
  s: c.s,
  speed: 0,
}
for (const back of [false, true]) {
  const state = launchByway(p, back),
    trip = { limit: 85 }
  let event,
    dist = 0,
    peak = 0
  for (let i = 0; i < 45000 && !event; i++) {
    const { x, z } = p
    event = followByway(state, p, trip, 0.025, free, () => false)
    const delta = Math.hypot(p.x - x, p.z - z)
    dist += delta
    peak = Math.max(delta, peak)
    assert.ok(delta < 0.49)
  }
  console.log(event, dist, peak, c.local(p), state, bywayNav(state, p).next)
  assert.equal(event, back ? 'rejoin' : 'overlook')
  assert.ok(dist > 5700)
}

for (const back of [false, true]) {
  const q = { ...c.world(68, 1.8), speed: 0 }
  const state = launchByway(q, back)
  assert.equal(state.path, back ? 'east' : 'shore')
  let event
  for (let i = 0; i < 21000 && !event; i++) {
    event = followByway(state, q, { limit: 85 }, 0.025, free, () => false)
  }
  assert.equal(
    event,
    back ? 'rejoin' : 'overlook',
    JSON.stringify([back, c.local(q), state]),
  )
}
