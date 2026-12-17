// Entrance plans share the highway controller, collision probes, steering arcs,
// and on-foot router with the return journey. Yaw zero looks along world -Z.
import { landing, localAt, worldAt } from './boarding.js'
import { nodes } from './blockGraph.js'
import { project } from './drivePath.js'
import { walkPath } from './footGuide.js'
import {
  barDistance,
  isControlled,
  controlFrame,
  phase,
} from './junctionCycle.js'
import { arc, manoeuvre } from './recovery.js'
import { approachPlan } from './sideReturn.js'
import { offshoot } from './townNetwork.js'

const delta = (a, b) => Math.atan2(Math.sin(a - b), Math.cos(a - b))
const noTraffic = () => false
const gap = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)

// Keep the navigation pin at the junction. Cruise brakes to a line ahead
// of it, honoring earlier charging, rest and traffic stops unchanged.
export function arrivalCruise(trip, p, dt, model, driver, site, cruise) {
  const target = trip.destination
  const { n, a } = site.approach
  const remaining = trip.dir * (n.s - p.s)
  if (remaining > 1400) return cruise(trip, p, dt, model, driver)
  const stop = n.s - trip.dir * (barDistance + 3.4)
  trip.destination = { ...target, s: stop }
  let event
  try {
    event = cruise(trip, p, dt, model, driver)
  } finally {
    trip.destination = target
  }
  if (remaining < 83 && trip.breakAt == null && !trip.breakTime)
    trip.signal = -Math.sign(Math.sin(a.angle - p.angle))
  if (event !== 'arrive') return event
  trip.auto = true
  trip.thrust = trip.yawRate = 0
  return 'enter'
}

function sweep(p, pieces, free) {
  for (const { k, left, gear } of pieces) {
    const count = Math.ceil(left / 0.4)
    for (let j = 0; j < count; j++) {
      p = arc(p, k, (left * gear) / count)
      if (!free(p)) return null
    }
  }
  return p
}

// Tangent, circular fillet and tangent, matching the exitPlan construction.
// Solve the start distance from the actual stopping pose in either lane.
function turnIn(p, { n, a }, free) {
  const yaw = delta(a.angle, p.angle)
  const rate = Math.sin(yaw)
  if (Math.abs(rate) < 0.25) return null
  const lane = Math.min(a.width * 0.17, 1.88)
  for (const radius of rate < 0
    ? [5.3, 4.55, 6.4, 7.4]
    : [7.4, 6.4, 5.3, 4.55, 8.6, 10]) {
    const k = Math.sign(yaw) / radius
    const left = Math.abs(yaw) * radius
    const end = arc(p, k, left)
    const start = (lane - offshoot(n, a, end.x, end.z)[1]) / rate
    if (start < 0 || start > 27) continue
    const plan = [
      { k: 0, left: start, gear: 1 },
      { k, left, gear: 1 },
    ]
    const q = sweep(p, plan, free)
    if (q) return { q, plan, signal: -Math.sign(yaw) }
  }
}

// Shift toward the right curb on two opposing arcs. When the requested
// bay faces inland, add a three-point turn at the same longitudinal station.
function park(q, { n, a }, run, side, free, reach) {
  const [d, u] = offshoot(n, a, q.x, q.z)
  const offset = a.width * 0.5 - 1.28
  const shift = offset - u
  const radius = 6.2
  const angle = Math.acos(1 - Math.abs(shift) / (2 * radius))
  const straight = run - d - 2 * radius * Math.sin(angle)
  if (straight < 1 || straight > reach) return null
  const begin = arc(q, 0, straight)
  if (!free(begin)) return null
  const plan = []
  for (const sign of [-1, 1])
    if (angle > 0.001)
      plan.push({
        k: (sign * Math.sign(shift)) / radius,
        left: angle * radius,
        gear: 1,
      })
  if (side < 0) {
    const r = Math.max(4.55, offset + 1.5)
    const alpha = Math.acos((1 - offset / r) / 2)
    for (const gear of [1, -1, 1]) {
      const left = r * (gear > 0 ? alpha : Math.PI - 2 * alpha)
      plan.push({ k: gear / r, left, gear })
    }
  }
  const end = sweep(begin, plan, free)
  if (!end) return null
  const bay = { ...end, s: project(end.x, end.z, n.s).s, speed: 0 }
  const hit = { n, a, d: run, u: offset * side }
  if (!approachPlan(bay, hit, free, noTraffic)) return null
  plan.unshift({ k: 0, left: straight, gear: 1 })
  return { plan, bay }
}

// A gate and its plaza anchor may be several blocks apart. The shortest
// connected walk can start by moving away from the entrance on a dogleg.
function approachBlocks(site) {
  const { n, a } = site.approach
  const start = nodes.find((v) => v.gate?.a === a && v.gate.n === n)
  if (!start || !site.anchor) return []
  const open = [{ node: start, distance: 0 }]
  const seen = new Set()
  while (open.length) {
    open.sort((a, b) => b.distance - a.distance)
    const here = open.pop()
    const { node } = here
    if (seen.has(node)) continue
    if (node.id === site.anchor) {
      const via = []
      for (let p = here.parent; p; p = p.parent) via.push(p.node)
      return via.reverse()
    }
    seen.add(node)
    for (const edge of node.edges) {
      const other = edge.from === node ? edge.to : edge.from
      if (!seen.has(other))
        open.push({
          node: other,
          distance: here.distance + edge.length,
          parent: here,
        })
    }
  }
  return null
}

// Follow the connected block from the end of the approach into the plaza.
// Never treat a partial A* result as a completed route through an obstacle.
export function arrivalWalk(site, bay, walkable) {
  const goal = site.walk[0]
  const via = approachBlocks(site)
  if (!via || !walkable(goal.x, goal.z)) return null
  const free = (x, z) => {
    const [u, v] = localAt(bay, { x, z })
    return (Math.abs(u) > 1.32 || Math.abs(v) > 2.74) && walkable(x, z)
  }
  for (const probe of [
    landing,
    [-1.4, -0.16],
    [-1.83, -0.56],
    [-1.39, -0.78],
  ]) {
    const q = worldAt(bay, ...probe)
    if (!free(q.x, q.z)) return null
  }
  let from = worldAt(bay, ...landing)
  const walk = []
  for (const to of [...via, goal]) {
    const start = from
    const count = Math.ceil(gap(start, to) / 44)
    for (let i = 1; i <= count; i++) {
      const target =
        i === count
          ? { x: to.x, z: to.z }
          : {
              x: start.x + ((to.x - start.x) * i) / count,
              z: start.z + ((to.z - start.z) * i) / count,
            }
      const path = walkPath(from, target, free)
      if (
        !path.length ||
        gap(path.at(-1), target) > 0.35 ||
        !free(target.x, target.z)
      )
        return null
      for (const { x, z } of path.slice(0, -1)) walk.push({ x, z })
      walk.push(target)
      from = target
    }
  }
  return walk
}

export function startArrival(site, p, dir, free, walkable, through = false) {
  const { n, a, d, u } = site.approach
  const turn = turnIn(p, site.approach, free)
  if (!turn) return null
  const lights = isControlled(n) ? controlFrame(n) : null
  const axis = lights?.inbound.find((e) => e.dir === dir)?.axis
  if (through)
    return {
      site,
      through,
      plan: [...turn.plan, { gear: 1, left: 19, k: 0 }],
      signal: turn.signal,
      axis,
      offset: lights?.offset,
      wait: 0,
      pause: 0,
      committed: false,
    }
  const preferred = Math.sign(u) || 1
  // Every candidate travels this same strip. Sweep it once, then only
  // check the diverging parking arcs and departure clearance per bay.
  let reach = 0.4
  while (reach < a.length && free(arc(turn.q, 0, reach))) reach += 0.4
  for (const side of [preferred, -preferred]) {
    if (side < 0 && a.median) continue
    for (let i = 0; i < 100; i++) {
      const run = d + Math.ceil(i / 2) * (i % 2 ? 1 : -1)
      if (run < 24 || run > a.length - (side < 0 ? 7 : 4)) continue
      const parking = park(turn.q, site.approach, run, side, free, reach)
      if (!parking) continue
      const walk = arrivalWalk(site, parking.bay, walkable)
      if (!walk) continue
      return {
        site,
        bay: parking.bay,
        walk,
        plan: [...turn.plan, ...parking.plan],
        signal: turn.signal,
        axis,
        offset: lights?.offset,
        wait: 0,
        pause: 0,
        committed: false,
      }
    }
  }
  return null
}

export function stepArrival(state, trip, p, dt, time, free, blocked) {
  const { plan, axis, offset } = state
  const piece = plan[0]
  if (!piece) return 'arrive'
  if (state.pause > 0) {
    state.pause -= dt
    return 'waiting'
  }
  if (
    !state.committed &&
    axis != null &&
    (phase(time, axis, offset) !== 2 || phase(time + 5.6, axis, offset) !== 2)
  ) {
    trip.signal = state.signal
    return 'waiting'
  }
  const q = { ...p }
  const left = piece.left
  manoeuvre(q, plan, dt, 8.2)
  if (!free(q) || blocked(q)) {
    if (piece !== plan[0]) plan.unshift(piece)
    piece.left = left
    p.speed = 0
    trip.thrust = -3
    state.wait += dt
    return state.wait > 4 ? 'blocked' : 'waiting'
  }
  state.wait = 0
  state.committed = true
  if (plan.length && plan[0].gear !== piece.gear) state.pause = 0.42
  const { n, a } = state.site.approach
  q.s = project(q.x, q.z, n.s).s
  trip.signal =
    offshoot(n, a, q.x, q.z)[0] < 12
      ? state.signal
      : piece.gear < 0
        ? 2
        : piece.k === 0
          ? 0
          : -Math.sign(piece.k)
  trip.thrust = (Math.abs(q.speed) - Math.abs(p.speed)) / Math.max(dt, 0.001)
  trip.yawRate = piece.k * q.speed
  Object.assign(p, q)
  if (plan.length) return 'moving'
  trip.signal = trip.thrust = trip.yawRate = 0
  trip.auto = false
  return 'arrive'
}
