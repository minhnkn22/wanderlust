// A detour through an existing highway junction, surveyed blocks and a
// curved scenic road. Reuse the normal turn-in, multi-point turn and rejoin.
import { cliff as site, chain, roundCorners } from './cliffRoute.js'
import link from './builder/cliffLink.json' with { type: 'json' }
import { waterfronts } from './waterfronts.js'
import { nodes } from './blockGraph.js'
import { arc, planReturn, manoeuvre } from './recovery.js'
import { cliffAt, coastalRoutes } from './cliffAccess.js'
import { scenicJunctions } from './townNetwork.js'
const clamp = (v, a, b) => Math.max(a, Math.min(b, v))
const delta = (a, b) => Math.atan2(Math.sin(a - b), Math.cos(a - b))
function gateFor(site) {
  const n = scenicJunctions.find((v) => v.id === site.tour.gateway)
  if (n)
    return {
      id: n.id,
      s: n.s,
      name: site.tour.title,
      streetName: n.cross,
      approach: { n, a: n.arms[0], d: 46, u: 0 },
    }
  return waterfronts.find((v) => v.id === site.tour.gateway)
}
export const gate = gateFor(site)
export const byways = coastalRoutes.map((site) => ({
  site,
  gate: gateFor(site),
}))
export function bywayFor(id) {
  return byways.find((b) => b.site.id === id)
}
function compileDrive({ site, gate }) {
  const cliffStops = site.stops
  const route = plan(site.road, false)
  if (!site.link) {
    return {
      direct: {
        ...route,
        end: site.tour.end ?? route.end,
        stations: site.tour.turns ?? [],
      },
    }
  }
  return connected()
  function connected() {
    const { n } = gate.approach
    const road = [
      site.local(n),
      ...site.tour.via.map((id) => site.local(nodes.find((q) => q.id === id))),
    ].map((q) => [q.x, q.z])
    const tie = site.local(nodes.find((n) => n.id === site.tour.junction))
    // Use the same centre as the painted lanes and their parking bounds until
    // the new survey takes over. The original curb bays sit close to the seam.
    const approach = [
      ...road,
      link.road[0],
      [tie.x, tie.z],
      ...link.road.filter(
        ([x, z]) => site.link.nearest(x, z).d > site.link.begin + 1,
      ),
    ]
    // Open bends are kept true to the survey. The two turning corners join
    // inside the cross section using a rounded centre line.
    return {
      west: plan([...approach, ...site.road.slice(site.tour.join + 1)]),
      east: plan([
        ...approach,
        ...site.road.slice(0, site.tour.join).reverse(),
      ]),
      shore: plan(site.road, false),
    }
  }
  function plan(points, linked = true) {
    const route = chain(roundCorners(roundCorners(points)))
    const stations = linked
      ? [
          route.nearest(0, 0).d,
          route.nearest(...link.road[site.tour.corner]).d,
          route.nearest(...link.road.at(-1)).d,
        ]
      : []
    const milestones = cliffStops
      .slice(0, -1)
      .map((q) => {
        const { x, z } = site.at(q.d)
        const pin = route.nearest(x, z)
        return pin.dist < 5 ? { d: pin.d, label: q.name } : null
      })
      .filter(Boolean)
    return { site, ...route, stations, milestones, end: route.length - 26 }
  }
}
for (const byway of byways) byway.roads = compileDrive(byway)
const roads = byways[0].roads
const loc = (p, route) =>
  route.nearest(p.x - route.site.anchor.x, p.z - route.site.anchor.z)
const axis = (route, d, u = 0, sign = 1) => {
  const site = route.site
  const k = route.at(d, u)
  return {
    x: site.anchor.x + k.x,
    z: site.anchor.z + k.z,
    angle: k.angle + (sign < 0 ? Math.PI : 0),
    s: site.s,
  }
}
export const driveGoal = ({ site, gate } = byways[0]) => ({
  id: 'route',
  wharf: gate.id,
  byway: site.id,
  s: gate.approach.n.s,
  name: site.stops.at(-1).name,
})
export function onByway(p) {
  if (cliffAt(p.x, p.z)) return true
  if (Math.abs(p.s - site.s) >= 600) return false
  const hit = loc(p, roads.west)
  return hit.d > 15 && hit.dist < 6.3
}
export function launchByway(p, returning = false) {
  // The first stretch by the wharf lies on the far side of the Bay Street
  // turn. A car there can either keep going west or turn inland at Bay.
  const coast = cliffAt(p.x, p.z)
  const site = coast?.site ?? byways[0].site
  const { roads } = bywayFor(site.id)
  const spur = coast && !coast.link && coast.d < site.join - 2
  const path = roads.direct
    ? 'direct'
    : spur
      ? returning
        ? 'east'
        : 'shore'
      : 'west'
  const route = roads[path]
  const hit = loc(p, route)
  const sign = returning || hit.d > route.end - 8 ? -1 : 1
  return {
    dir: sign,
    d: hit.d,
    goal: sign === 1 ? route.end : 46,
    ready: false,
    id: site.id,
    path,
  }
}
export function turnCue(d, dir, route = roads.west) {
  const { stations, end, site } = route
  const ends = site.tour.streets,
    target = site.stops.at(-1)
  const i = stations.filter((v) => d > v).length
  const next = dir === 1 ? i : i - 1
  const left = stations[next]
  return left == null
    ? {
        kind: 'arrive',
        d: Math.abs(d - (dir > 0 ? end : 46)),
        label: dir > 0 ? target.name : 'Highway 1',
      }
    : {
        kind:
          delta(route.at(left + 8).angle, route.at(left - 8).angle) * dir > 0
            ? 'left'
            : 'right',
        d: Math.abs(left - d),
        label: ends[dir === 1 ? next + 1 : next],
      }
}
export function bywayNav(state, p) {
  const { goal, dir, d } = state
  const { site, roads } = bywayFor(state.id)
  const route = roads[state.path]
  const line = [p.x, p.z]
  for (let t = d + 4 * dir; dir * (goal - t) > 0; t += dir * 7) {
    const a = axis(route, t, 1.77 * dir)
    line.push(a.x, a.z)
  }
  const q = axis(route, goal, dir * 1.77)
  line.push(q.x, q.z)
  let next = turnCue(d, dir, route)
  for (const m of route.milestones) {
    const gap = (m.d - d) * dir
    if (gap > 0 && gap < next.d)
      next = { kind: 'straight', d: gap, label: m.label }
  }
  const ends = site.tour.streets
  const name = route.stations.length
    ? ends[route.stations.filter((v) => d > v).length]
    : site.name
  return {
    d: Math.abs(goal - d),
    next,
    line,
    street: { name },
    onFoot: false,
    byway: true,
    caption: dir < 0 ? 'Highway 1' : site.stops.at(-1).name,
  }
}
function bendSpeed(route, d, sign) {
  let cap = 17.8
  for (let j = 0; j < 55; j += 3) {
    const u = d + j * sign
    const k = Math.abs(delta(route.at(u + 3).angle, route.at(u - 3).angle)) / 6
    cap = Math.min(
      cap,
      Math.sqrt(3.4 / Math.max(0.00001, k) + 7 * Math.max(0, j - 3)),
    )
  }
  return cap
}
export function followByway(state, p, trip, dt, free, blocked) {
  const { dir, goal } = state
  const { site, roads } = bywayFor(state.id)
  const route = roads[state.path]
  const hit = loc(p, route)
  state.d = hit.d
  const old = p.speed
  const heading = axis(route, hit.d, 0, dir)
  const yaw = delta(p.angle, heading.angle)
  const remaining = dir * (goal - hit.d)
  const lane = route.stations.length && hit.d < 427 ? 1.18 : 1.79
  const dist =
    remaining < 22 && dir > 0
      ? lane + 1.12 * (1 - clamp(remaining / 22, 0, 1))
      : lane
  if (!state.ready) {
    if (Math.abs(yaw) > 0.58 || old < -0.1) {
      if (!state.plan) {
        if (Math.abs(old) > 0.2) {
          const ds = Math.sign(old) * Math.max(0, Math.abs(old) - dt * 6)
          const q = arc(p, 0, ds * dt)
          if (free(q)) Object.assign(p, q, { speed: ds })
          else p.speed = 0
          return
        }
        state.plan = planReturn(p, heading, 1, free, blocked, lane)
        if (!state.plan) return 'blocked'
      }
      if (state.plan.length) {
        const k = manoeuvre(p, state.plan, dt)
        trip.yawRate = k * p.speed
        trip.signal = 2
        return
      }
    }
    state.ready = true
    state.offset = dir * hit.u - lane
    state.begin = hit.d
  }
  if (remaining <= 0.038) {
    p.speed = 0
    trip.signal = trip.thrust = 0
    return dir < 0 ? 'rejoin' : 'overlook'
  }
  const cap = Math.min(
    bendSpeed(route, hit.d, dir),
    Math.max(2, trip.limit * 0.44704),
    Math.sqrt(6.1 * remaining),
  )
  const speed = clamp(
    cap,
    Math.max(0, old - 4.6 * dt),
    Math.max(0.15, old + 2.65 * dt),
  )
  const advance = Math.min(remaining, dt * speed)
  // Aim down the lane with a short lookahead. Integrate a bicycle arc
  // from the current pose, including during a manual-to-Auto handoff.
  const ahead = clamp(3 + speed * 0.21, 3.1, 7.8)
  const offset =
    dist +
    state.offset * clamp(1 - (Math.abs(hit.d - state.begin) + ahead) / 18, 0, 1)
  const goalPose = axis(route, hit.d + dir * ahead, dir * offset)
  const look = Math.atan2(p.x - goalPose.x, p.z - goalPose.z)
  const k = clamp(
    (2 * Math.sin(delta(look, p.angle))) /
      Math.max(1, Math.hypot(p.x - goalPose.x, p.z - goalPose.z)),
    -0.22,
    0.22,
  )
  const pos = arc(p, k, advance)
  if (!free(pos) || blocked(pos)) {
    p.speed = 0
    trip.thrust = -4
    if ((state.wait = (state.wait || 0) + dt) > 1) {
      state.ready = false
      state.plan = null
      state.wait = 0
      if ((state.tries = (state.tries || 0) + 1) > 2) return 'blocked'
    }
    return
  }
  state.wait = 0
  const next = turnCue(hit.d, dir, route)
  trip.signal =
    next.d < 28 && next.kind !== 'arrive'
      ? next.kind === 'left'
        ? -1
        : 1
      : remaining < 21 && dir > 0
        ? 1
        : 0
  trip.thrust = (speed - old) / dt
  trip.yawRate = k * speed
  Object.assign(p, pos, { s: site.s, speed })
}
