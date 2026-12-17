import assert from 'node:assert/strict'
import { bay as c } from '../src/bayRoute.js'
import { cliffAt, cliffClear } from '../src/cliffAccess.js'
import {
  launchByway,
  followByway,
  bywayNav,
  bywayFor,
  driveGoal,
} from '../src/cliffDrive.js'
import { worldAt } from '../src/boarding.js'
import { streetProjection } from '../src/routePosition.js'
const context = bywayFor(c.id)
const free = (p) =>
  [-1.38, 0, 1.38].every((u) => {
    const q = worldAt(p, 0, u),
      hit = cliffAt(q.x, q.z)
    return hit && cliffClear(hit, 1.02)
  })
const pins = c.stops.map((q) => {
  const hit = cliffAt(q.x, q.z)
  assert.ok(hit && cliffClear(hit, 0.28), q.name)
  const geo = streetProjection(c.tour.geo, c.local(q))
  return [q.name, geo.lat.toFixed(5), geo.lon.toFixed(5)]
})
console.log('walks', pins)
assert.equal(driveGoal(context).s, c.s)
const p = { ...c.world(30, 1.53), speed: 0 }
for (const back of [false, true]) {
  const state = launchByway(p, back),
    trip = { limit: 85 }
  let event,
    dist = 0,
    peak = 0,
    min = Infinity
  for (let i = 0; i < 85000 && !event; i++) {
    const { x, z } = p
    event = followByway(state, p, trip, 0.025, free, () => false)
    const delta = Math.hypot(p.x - x, p.z - z)
    dist += delta
    if (i % 10 === 0 && state.ready && state.d > 60)
      min = Math.min(min, state.dir * c.roadAt(...Object.values(c.local(p))).u)
    peak = Math.max(delta, peak)
    assert.ok(delta < 0.49)
  }
  console.log(
    event,
    dist,
    peak,
    min,
    c.local(p),
    state,
    bywayNav(state, p).next,
  )
  assert.equal(event, back ? 'rejoin' : 'overlook')
  assert.ok(dist > 10800)
}
