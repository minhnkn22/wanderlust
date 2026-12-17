// Full stop-to-stop and stop-to-park walks with the same body dimensions and
// guide tolerance as play.js. Only the DOM menu is stubbed. No moving traffic.
import assert from 'node:assert/strict'
import { registerHooks } from 'node:module'
import { cliffAt, cliffClear } from '../src/cliffAccess.js'
import { bay } from '../src/bayRoute.js'
import { walkPath } from '../src/footGuide.js'
import { approachPath, landing, localAt, worldAt } from '../src/boarding.js'

const hooks = registerHooks({
  resolve(id, context, next) {
    if (id === './portMenu.js')
      return {
        url: 'data:text/javascript,export function show(){throw Error("unexpected DOM")}',
        shortCircuit: true,
      }
    return next(id, context)
  },
})
const { cliffWalk } = await import('../src/cliffWalk.js')
hooks.deregister()

const gap = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
const stats = {
  routes: 0,
  exits: 0,
  boards: 0,
  between: 0,
  probes: 0,
  trailProbes: 0,
  failedProbes: 0,
  detours: 0,
  distance: 0,
  longestDetour: 0,
}
const failures = []
const blocked = new Map()
const label = (p) => {
  const q = bay.local(p)
  return 'x=' + q.x.toFixed(2) + ' z=' + q.z.toFixed(2)
}
function room(x, z, radius) {
  const hit = cliffAt(x, z)
  stats.probes++
  const free =
    hit?.site === bay && Number.isFinite(hit.height) && cliffClear(hit, radius)
  if (!free) {
    stats.failedProbes++
    const key = label({ x, z })
    if (blocked.size < 12)
      blocked.set(key, hit ? hit.d.toFixed(2) : 'outside route')
  }
  return free
}
function checkExit(car) {
  // Match the seat, sill, foot and door clearance probes in exit().
  for (const [u, v] of [
    landing,
    [-1.4, -0.16],
    [-1.83, -0.56],
    [-1.39, -0.78],
  ]) {
    const p = worldAt(car, u, v)
    assert.ok(room(p.x, p.z, 0.245), 'door ' + label(p))
  }
  stats.exits++
  return worldAt(car, ...landing)
}
function walk(p, car, target) {
  const g = cliffWalk(p, car, target)
  assert.ok(g?.stops.length, 'No walk from ' + label(p) + ' to ' + target)
  const back = target === 'car'
  assert.equal(g.back, back)
  const goal = back
    ? worldAt(car, ...landing)
    : bay.stops.find((s) => s.id === target)
  assert.ok(gap(g.stops.at(-1), goal) < 1e-6, 'Wrong destination')
  const free = (x, z) => {
    if (!room(x, z, 0.27)) return false
    const [u, v] = localAt(car, { x, z })
    return Math.abs(u) > 1.25 || Math.abs(v) > 2.76
  }
  assert.ok(free(p.x, p.z), 'bad origin ' + label(p))
  for (const q of g.stops) {
    let retries = 0
    while (gap(p, q) >= 0.41) {
      if (++retries > 5)
        throw Error('stalled at ' + label(p) + ' near ' + label(q))
      const path = walkPath(p, q, free)
      if (!path.length)
        throw Error('no footpath at ' + label(p) + ' toward ' + label(q))
      let walked = 0
      const direct = gap(p, q)
      for (const to of path) {
        const length = gap(p, to)
        assert.ok(Number.isFinite(length))
        walked += length
        p = to
      }
      if (walked > direct + 0.02) {
        stats.detours++
        stats.longestDetour = Math.max(stats.longestDetour, walked - direct)
      }
      stats.distance += walked
    }
  }
  assert.ok(gap(p, goal) < 0.41)
  if (back) {
    assert.ok(
      approachPath(car, p, ({ x, z }) => room(x, z, 0.266)),
      'No path to the driver door at ' + label(p),
    )
    stats.boards++
  }
  stats.routes++
  return p
}

// Probe across the transition from sidewalk to trail much more finely than
// the guide's 20 cm steps. Even a few centimetres of blocked ground can trap
// a player walking slowly or approaching the trail at an angle.
assert.ok(bay.trails.length)
for (const trail of bay.trails) {
  for (let d = 0; d < trail.length; d += d < 22 ? 0.02 : 0.16) {
    for (const u of d < 22 ? [-0.5, 0, 0.5] : [0]) {
      const p = trail.at(d, u)
      const x = p.x + bay.anchor.x
      const z = p.z + bay.anchor.z
      assert.ok(room(x, z, 0.27), 'Trail blocked at ' + label({ x, z }))
      stats.trailProbes++
    }
  }
}

assert.equal(bay.stops.length, 7)
assert.equal(new Set(bay.stops.map((q) => q.id)).size, bay.stops.length)
function trial(name, fn) {
  try {
    fn()
  } catch (error) {
    const message = name + ' — ' + error.message
    console.error(message)
    failures.push(message)
  }
}
for (const start of bay.stops) {
  const car = bay.world(start.d, 2.94)
  assert.ok(room(start.x, start.z, 0.27), start.name)
  // Normal stop shortcut and the opposite direction during manual travel.
  for (const dir of [1, -1])
    trial(start.id + ' parking ' + dir, () => {
      const parked = bay.world(start.d, 2.94 * dir, dir)
      const p = walk(checkExit(parked), parked, start.id)
      walk(p, parked, 'car')
    })
  for (const end of bay.stops)
    if (start !== end)
      trial(start.id + ' to ' + end.id, () => {
        const p = walk(start, car, end.id)
        walk(p, car, 'car')
        stats.between++
      })
}
console.log(
  'Monterey walk coverage',
  stats,
  'blocked ground samples',
  Object.fromEntries(blocked),
)
assert.deepEqual(failures, [])
assert.equal(stats.between, 42)
assert.equal(stats.boards, 56)
assert.equal(stats.exits, 14)
