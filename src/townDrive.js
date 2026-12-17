import { maneuver, crawl } from './maneuver.js'
import { network, distanceTo as gap } from './streets.js'
const clamp = (v, l, h) => Math.max(l, Math.min(v, h))
const mix = (a, b, f) => ({
  x: a.x + (b.x - a.x) * f,
  z: a.z + (b.z - a.z) * f,
})
const bearing = (a, b) => Math.atan2(a.x - b.x, a.z - b.z)
const diff = (a) => Math.atan2(Math.sin(a), Math.cos(a))
export function inCity(data, p, edge = 64) {
  const [l, t, r, b] = data.extent || [-808, -808, 808, 808]
  return p.x > l + edge && p.x < r - edge && p.z > t + edge && p.z < b - edge
}
function snap(p, a, b) {
  const dx = b.x - a.x,
    dz = b.z - a.z
  return mix(
    a,
    b,
    clamp(
      ((p.x - a.x) * dx + (p.z - a.z) * dz) / (dx * dx + dz * dz || 1),
      0,
      1,
    ),
  )
}
// Work backwards from the destination. A lane can only be chosen if it
// reaches the goal and has a way back to the district's highway gateway.
const districts = new WeakMap()
export function highwayReturn(plan, length) {
  return {
    id: 'route',
    name: plan.junction?.route || 'Highway 1',
    resume: true,
    s: plan.station > length - 600 ? plan.station - 550 : plan.station + 550,
  }
}
export function exitPoint(data, join) {
  return join
    ? { x: join.x, z: join.z - 14.7 }
    : { x: data.entry[0], z: data.entry[1] }
}
function costs(roads, goal, reachable) {
  const ends = []
  let best = Infinity
  for (const e of roads.lanes) {
    if (reachable && !reachable.has(e.b)) continue
    const q = snap(goal, e.a, e.b)
    const d = gap(q, goal) + Math.max(0, 8 - e.w) * 0.6
    best = Math.min(best, d)
    ends.push({ e, q, d })
  }
  const via = new Map(),
    queue = [],
    targets = new Map()
  function add(a, cost, to, w) {
    if ((via.get(a)?.cost ?? Infinity) <= cost + 1e-6) return
    via.set(a, { cost, to, w })
    queue.push(a)
  }
  for (const { e, q, d } of ends) {
    if (d > best + 2) continue
    targets.set(e, { q, d })
    add(e.a, d * 4 + gap(e.a, q), q, e.w)
  }
  for (let i = 0; i < queue.length; i++) {
    const v = queue[i]
    for (const e of roads.incoming.get(v) || []) {
      const corridor = goal.scenic?.find(
        ([l, t, r, b]) => v.x >= l && v.x <= r && v.z >= t && v.z <= b,
      )
      add(e.a, via.get(v).cost + e.cost * (corridor?.[4] ?? 1), v, e.w)
    }
  }
  return { via, targets }
}
export function routing(data, join) {
  if (districts.get(data)?.join === join && districts.has(data))
    return districts.get(data)
  const { nodes } = network(data, true)
  const legal = (q) => inCity(data, q) && (!join || q.z <= join.z - 9)
  const incoming = new Map(),
    lanes = []
  for (const a of nodes)
    if (legal(a))
      for (const [b, cost, w, direction] of a.edges) {
        if (!legal(b)) continue
        const lane = { a, b, cost, w, direction }
        if (!incoming.has(b)) incoming.set(b, [])
        incoming.get(b).push(lane)
        lanes.push(lane)
      }
  const r = { lanes, incoming, join, exit: exitPoint(data, join) }
  r.home = costs(r, r.exit)
  districts.set(data, r)
  return r
}
export function driveLine(data, p, goal, join) {
  const roads = routing(data, join)
  const home = !goal || gap(goal, roads.exit) < 1
  const { via, targets } = home
    ? roads.home
    : costs(roads, goal, roads.home.via)
  let best = Infinity,
    start
  for (const e of roads.lanes) {
    const { a, b, w } = e
    const q = snap(p, a, b),
      end = targets.get(e)
    const direct = end && gap(a, q) <= gap(a, end.q) + 0.01
    const cost = direct
      ? gap(q, end.q) + end.d * 4
      : gap(q, b) + (via.get(b)?.cost ?? Infinity)
    if (!Number.isFinite(cost)) continue
    const score =
      gap(q, p) +
      0.65 * Math.max(0, 8 - w) +
      0.015 * cost +
      (1 - Math.cos(p.angle - bearing(a, b))) * 1.5
    if (score < best) {
      best = score
      start = { q, w, to: direct ? end.q : b }
    }
  }
  if (!start) return []
  const line = [{ ...start.q, w: start.w }]
  for (let step = start; step; step = via.get(step.to))
    line.push({ x: step.to.x, z: step.to.z, w: step.w })
  return line
}
function bake(points) {
  let d = 0
  const path = []
  for (const q of points) {
    if (path.length) {
      const len = gap(path.at(-1), q)
      if (len < 0.01) continue
      d += len
    }
    path.push({ ...q, d })
  }
  return path
}
function point(path, d) {
  let lo = 0,
    hi = path.length - 1
  if (d <= 0) return path[0]
  if (d >= path[hi].d) return path[hi]
  while (hi - lo > 1) {
    const k = (lo + hi) >> 1
    if (path[k].d < d) lo = k
    else hi = k
  }
  const a = path[lo],
    b = path[hi]
  return mix(a, b, (d - a.d) / (b.d - a.d))
}
export function pose(path, d) {
  return {
    ...point(path, d),
    angle: bearing(point(path, d - 1), point(path, d + 1)),
  }
}
export function townPath(data, p, goal, join, side = 1) {
  return lanePath(driveLine(data, p, goal, join), side)
}
export function lanePath(line, side = 1) {
  if (line.length < 2) return []
  // Offset from the centre line into the travel lane. Round corners
  // before integrating arc length so turn speed is independent of FPS.
  const segments = []
  for (let i = 1; i < line.length; i++) {
    const a = line[i - 1],
      b = line[i],
      length = gap(a, b)
    if (length < 0.2) continue
    const angle = bearing(a, b),
      off = side * clamp((b.w - 4) * 0.36, 0, 2.65)
    const offset = (q) => ({
      x: q.x + off * Math.cos(angle),
      z: q.z - off * Math.sin(angle),
    })
    segments.push({ a: offset(a), b: offset(b), angle, length })
  }
  // Inside a turn the offset legs cross BEFORE the map node. Joining
  // their raw ends makes a tiny backwards loop across the other lane.
  for (let i = 1; i < segments.length; i++) {
    const prev = segments[i - 1],
      next = segments[i]
    const delta = diff(next.angle - prev.angle)
    if (delta * side > -0.42 || Math.abs(delta) > 2.48) continue
    const t =
      -(
        (prev.b.x - next.a.x) * Math.cos(next.angle) -
        (prev.b.z - next.a.z) * Math.sin(next.angle)
      ) / Math.sin(delta)
    const corner = {
      x: prev.b.x - Math.sin(prev.angle) * t,
      z: prev.b.z - Math.cos(prev.angle) * t,
    }
    const trim = Math.min(7, 0.46 * prev.length, 0.46 * next.length)
    if (gap(prev.b, corner) >= trim || gap(next.a, corner) >= trim) continue
    prev.b = mix(prev.b, prev.a, trim / gap(prev.a, prev.b))
    next.a = mix(next.a, next.b, trim / next.length)
    prev.corner = corner
  }
  const samples = []
  for (const [i, { a, b, corner }] of segments.entries()) {
    for (let k = 0, n = Math.ceil(gap(a, b) / 0.85); k <= n; k++)
      samples.push(mix(a, b, k / n))
    if (corner) {
      const to = segments[i + 1].a
      for (let j = 1; j < 12; j++) {
        const u = j / 12
        samples.push(mix(mix(b, corner, u), mix(corner, to, u), u))
      }
    }
  }
  return smooth(samples)
}
export function smooth(samples) {
  for (let pass = 0; pass < 5; pass++)
    samples = samples.map((q, i) =>
      i > 0 && i < samples.length - 1
        ? mix(q, mix(samples[i - 1], samples[i + 1], 0.5), 0.68)
        : q,
    )
  return bake(samples)
}
export function startTown(path, p) {
  if (path.length < 2) return null
  const h = pose(path, 0)
  const delta = Math.abs(diff(h.angle - p.angle)),
    span = gap(p, h)
  const wrong = delta > 1.43
  let rescue = gap(p, h) > 11 || wrong
  if (
    wrong &&
    delta > 2.5 &&
    span >= 3.8 &&
    span <= 9 &&
    Math.abs(p.speed) < 5
  ) {
    const arc = Array.from({ length: 16 }, (_, i) => {
      const angle = (Math.PI * i) / 16,
        center = mix(p, h, (1 - Math.cos(angle)) / 2),
        r = (Math.sin(angle) * span) / 2
      return {
        x: center.x - Math.sin(p.angle) * r,
        z: center.z - Math.cos(p.angle) * r,
      }
    })
    path = smooth([...arc, ...path])
    rescue = false
  } else if (!rescue) {
    const blend = Math.min(path.at(-1).d, Math.max(7, gap(p, h) * 2.4))
    const a = { x: p.x - 2 * Math.sin(p.angle), z: p.z - 2 * Math.cos(p.angle) }
    path = bake(
      path.map((r) => {
        const u = clamp(r.d / blend, 0, 1)
        return mix(mix(p, a, Math.min(1, r.d / 2)), r, u * u * (3 - 2 * u))
      }),
    )
  }
  return { path, d: 0, wait: 0, rescue, delay: 0, reroutes: 0 }
}
export const townCeiling = 60 * 0.44704
export function stepTown(
  c,
  p,
  dt,
  { limit, signal, clear, busy, intersection, exitSpeed = 0 },
) {
  const path = c.path,
    end = path.at(-1).d
  if (c.rescue) {
    c.delay += dt
    const free = (q) =>
      clear(q) &&
      !busy(q) &&
      !(
        signal &&
        signal.phase !== 'green' &&
        Math.abs(q.z - signal.z) < 3 &&
        q.x > signal.left &&
        q.x < signal.right
      )
    if (c.detour) {
      const result = crawl(c.detour, p, dt, free)
      if (result === 'joined') {
        c.d = c.rejoin
        c.detour = c.search = null
        c.rescue = c.attempted = false
        c.wait = c.delay = p.speed = 0
        c.reroutes++
        return 'drive'
      }
      if (result !== 'obstructed') return result
      c.detour = null
    }
    p.speed = Math.sign(p.speed) * Math.max(0, Math.abs(p.speed) - dt * 9)
    if (c.delay < 0.38 || p.speed) return 'recover'
    if (!c.attempted) {
      if (!c.search) {
        c.rejoin = Math.min(end, c.d + 11)
        c.search = maneuver(p, pose(path, c.rejoin), free)
      }
      const { done, value } = c.search.next()
      if (!done) return 'recover'
      c.search = null
      c.attempted = true
      if (value) {
        c.detour = value
        return 'maneuver'
      }
    }
    // Failed or disconnected local search. Retain the clear-lane rescue.
    for (
      let k = Math.min(end, c.d + (c.wait > 0 ? 7 : 0));
      k <= end + 0.01;
      k = Math.min(end, k + 3)
    ) {
      const q = pose(path, k)
      if (clear(q) && !busy(q)) {
        Object.assign(p, q, { speed: 0 })
        c.d = k
        c.reroutes++
        c.wait = c.delay = 0
        c.attempted = false
        c.rescue = false
        return 'restored'
      }
      if (k >= end) break
    }
    return c.delay > 1.5 ? 'blocked' : 'recover'
  }
  if (end - c.d < 0.16) {
    p.speed = Math.min(p.speed, exitSpeed)
    return 'arrived'
  }
  const here = pose(path, c.d)
  let cap = Math.min(
      limit,
      townCeiling,
      Math.sqrt(exitSpeed ** 2 + 7 * (end - c.d)),
    ),
    red = false
  c.stop = intersection?.(p)
  if (c.stop) {
    cap = Math.min(cap, c.stop.cap)
    red = true
  }
  const horizon = Math.max(26, p.speed ** 2 / 7 + p.speed * 0.7 + 8)
  const bend = diff(
    pose(path, c.d + Math.max(9, p.speed * 1.5)).angle - here.angle,
  )
  c.indicator = Math.abs(bend) > 0.42 ? -Math.sign(bend) : 0
  for (let ahead = 0; ahead <= horizon; ahead += 1.25) {
    const q = pose(path, Math.min(end, c.d + ahead))
    const turn = Math.abs(diff(q.angle - here.angle))
    if (turn > 0.17)
      cap = Math.min(cap, Math.sqrt(8 + 7 * Math.max(0, ahead - 3)))
    if (
      signal &&
      signal.phase !== 'green' &&
      Math.abs(q.z - signal.z) < 1.8 &&
      q.x > signal.left &&
      q.x < signal.right &&
      Math.abs(p.z - signal.z) > 3.6
    ) {
      cap = Math.min(cap, Math.sqrt(9 * Math.max(0, ahead - 4.2)))
      red = true
    }
    if (busy(q)) {
      cap = Math.min(cap, Math.sqrt(8 * Math.max(0, ahead - 1.8)))
      break
    }
    if (c.d + ahead >= end) break
  }
  const speed = Math.max(0, p.speed + clamp(cap - p.speed, -dt * 7, dt * 2.7))
  const d = Math.min(end, c.d + speed * dt),
    next = pose(path, d)
  if (clear(next) && !busy(next)) {
    Object.assign(p, next, {
      speed,
      angle: p.angle + diff(next.angle - p.angle),
    })
    c.d = d
  } else p.speed = 0
  c.wait = p.speed < 0.18 && !red ? c.wait + dt : 0
  if (c.wait > 3.2) c.rescue = true
  return red ? 'signal' : 'drive'
}

// Reuse the directed lane solver for manual guidance. Replan only when
// the player leaves this route, including after a missed turn.
export function laneGuide(data, goal, join, side) {
  let path = [],
    anchor
  return (p) => {
    const line = [p.x, p.z]
    const target = goal || exitPoint(data, join)
    const near = gap(p, target) < 23
    if (!near) {
      let i = 0,
        best = Infinity
      for (let j = 0; j < path.length; j++) {
        const d = gap(path[j], p)
        if (d < best) {
          best = d
          i = j
        }
      }
      if (best > 9 && (!anchor || gap(anchor, p) > 6)) {
        path = townPath(data, p, target, join, side)
        anchor = { x: p.x, z: p.z }
        i = 0
      }
      for (let j = i; j < path.length; j += 3) {
        const q = path[j]
        if (q.d - path[i].d >= 6) line.push(q.x, q.z)
      }
    }
    line.push(target.x, target.z)
    return line
  }
}
