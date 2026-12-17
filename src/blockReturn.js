// A block graph contains short undirected street segments. A gate joins one
// segment to a surveyed side road, which has its own stop line and signal.
import { arc } from './recovery.js'
import { approachPlan } from './sideReturn.js'
import { offshoot } from './townNetwork.js'

const clamp = (x, lo, hi) => Math.max(lo, Math.min(x, hi))

// Search both ends separately. A barricade, parked car or a difficult first
// turn can make the second route to the same junction the useful one.
function routes(hit, dir, p) {
  if (!hit?.edge) return []
  const { edge } = hit
  const d = clamp(hit.d, 0, edge.length)
  const station = edge.from.s + ((edge.to.s - edge.from.s) * d) / edge.length
  const out = []
  for (const sign of [1, -1]) {
    const node = sign > 0 ? edge.to : edge.from
    const gear = sign * Math.cos(p.angle - edge.angle) < 0 ? -1 : 1
    const open = [{ node, via: edge, cost: sign > 0 ? edge.length - d : d }]
    const seen = new Set()
    while (open.length) {
      let i = 0
      for (let j = 1; j < open.length; j++)
        if (open[j].cost < open[i].cost) i = j
      const [step] = open.splice(i, 1)
      const { node, cost } = step
      if (seen.has(node)) continue
      seen.add(node)
      if (node.gate) {
        const { n, a } = node.gate
        const handoff = Math.min(22, a.length - 2)
        // Reversing down a long side road is a last resort. For similar
        // distances prefer a merge further along the intended highway trip.
        const backtrack = clamp((station - n.s) * dir, 0, 120)
        const distance = cost + a.length - handoff
        const score = distance + backtrack * 0.36 + (gear < 0 ? 95 : 0)
        out.push({ step, gear, score, gate: node.gate, handoff })
      }
      for (const via of node.edges) {
        if (via === edge) continue
        const next = via.from === node ? via.to : via.from
        if (!seen.has(next))
          open.push({ node: next, via, parent: step, cost: cost + via.length })
      }
    }
  }
  return out.sort((a, b) => a.score - b.score)
}

function waypoints(p, route) {
  const {
    gate: { n, a },
    handoff,
  } = route
  const path = []
  for (let step = route.step; step; step = step.parent) {
    const { x, z } = step.node
    path.push({ x, z, width: step.via.width })
  }
  path.reverse()
  path.unshift({ x: p.x, z: p.z })
  path.push({
    x: n.x + a.dx * handoff,
    z: n.z + a.dz * handoff,
    width: a.width,
  })
  return path
}

// Cheap map preview. During a manoeuvre the checked, curved path takes
// precedence, as a blocked street may have changed the choice of gate.
export function neighborhoodPath(hit, dir, p) {
  const route = routes(hit, dir, p)[0]
  if (!route) return null
  return {
    points: waypoints(p, route).map(({ x, z }) => ({ x, z })),
    gate: route.gate,
  }
}

function centerline(p, hit, route) {
  const { edge } = hit
  const d = clamp(hit.d, 0, edge.length)
  const path = waypoints(p, route)
  path[0] = { x: edge.from.x + d * edge.dx, z: edge.from.z + d * edge.dz }
  const legs = []
  let end = 0
  for (let i = 1; i < path.length; i++) {
    const { x, z } = path[i - 1],
      b = path[i]
    const length = Math.hypot(b.x - x, b.z - z)
    if (length < 0.001) continue
    legs.push({
      x,
      z,
      dx: (b.x - x) / length,
      dz: (b.z - z) / length,
      start: end,
      end: end + length,
      width: b.width,
    })
    end += length
  }
  return legs
}

// Look ahead along the route, including through a corner. Moving one
// constant-curvature arc at a time keeps the prediction and playback identical.
function steer(p, route, legs, free, blocked, bias, lead) {
  const {
    gate: { n, a },
    gear,
  } = route
  const plan = [],
    points = [{ x: p.x, z: p.z }]
  const tail = legs.at(-1)
  // Keep the same three footprint probes as the recovery controller. The
  // union of the incoming and outgoing roadbeds allows a rounded turn.
  const onRoad = (x, z) =>
    legs.some((leg) => {
      const tx = x - leg.x,
        tz = z - leg.z
      const d = clamp(tx * leg.dx + tz * leg.dz, 0, leg.end - leg.start)
      if (
        leg === tail &&
        a.median &&
        d > 0 &&
        Math.abs(tz * leg.dx - tx * leg.dz) < 1.65
      )
        return false
      return (
        (tx - d * leg.dx) ** 2 + (tz - d * leg.dz) ** 2 <=
        (leg.width / 2 - 1.02) ** 2
      )
    })
  const clear = (q) =>
    onRoad(q.x, q.z) &&
    onRoad(q.x + 1.38 * Math.sin(q.angle), q.z + 1.38 * Math.cos(q.angle)) &&
    onRoad(q.x - 1.38 * Math.sin(q.angle), q.z - 1.38 * Math.cos(q.angle)) &&
    free(q)
  const limit = tail.end + 15
  let q = p,
    progress = 0
  for (let travel = 0; travel < limit;) {
    let nearest = Infinity,
      target
    for (const leg of legs) {
      if (leg.end < progress - 2) continue
      if (leg.start > progress + 9) break
      const along = clamp(
        (q.x - leg.x) * leg.dx + (q.z - leg.z) * leg.dz,
        0,
        leg.end - leg.start,
      )
      const gap = Math.hypot(
        q.x - leg.x - along * leg.dx,
        q.z - leg.z - along * leg.dz,
      )
      if (gap < nearest) {
        nearest = gap
        target = leg.start + along
        if (gap > leg.width * 0.5 + 0.35) target = null
      }
    }
    if (target == null) return null
    progress = Math.max(progress, target)
    const remaining = tail.end - progress
    if (remaining < 0.08) {
      const [d, u] = offshoot(n, a, q.x, q.z)
      if (
        d < 17 ||
        d > a.length ||
        Math.abs(u) > a.width / 2 - 1 ||
        gear * Math.cos(q.angle - a.angle) > -0.9
      )
        return null
      if (!approachPlan(q, { n, a, d, u }, free, blocked)) return null
      points.push({ x: q.x, z: q.z })
      return { plan, points, gate: route.gate }
    }
    const look = progress + lead
    const leg = legs.find((l) => l.end > look) || tail
    // Leave room for curb parking on the final road and settle on the
    // inbound side before handing off to the stop-line controller.
    const offset =
      leg === tail
        ? Math.min(2.28, a.width * 0.23)
        : Math.min(1.85, leg.width * 0.2) * bias
    const x = leg.x + leg.dx * (look - leg.start) - leg.dz * offset - q.x
    const z = leg.z + leg.dz * (look - leg.start) + leg.dx * offset - q.z
    const k = clamp(
      (-2 * (x * Math.cos(q.angle) - z * Math.sin(q.angle))) /
        Math.max(0.1, x * x + z * z),
      -0.218,
      0.218,
    )
    const left = Math.min(1.2, remaining)
    q = advance(q, k, left, gear, travel < 4 ? free : clear, blocked)
    if (!q) return null
    plan.push({ k, left, gear })
    travel += left
    if (plan.length % 4 === 0 && remaining > 1.3)
      points.push({ x: q.x, z: q.z })
  }
  return null
}

function advance(q, k, left, gear, free, blocked) {
  const steps = Math.ceil(left / 0.4)
  for (let j = 0; j < steps; j++) {
    q = arc(q, k, (gear * left) / steps)
    if (!free(q) || blocked(q)) return null
  }
  return q
}

// For a three-point turn starting at angle e to the street, net lateral
// shift is R(1 + cos(e) - 4cos(alpha)). Solve for the angle that finishes
// in the opposite lane, parallel to the street.
function turnAround(p, edge, free, blocked, first) {
  const alignment = Math.cos(p.angle - edge.angle)
  if (Math.abs(alignment) < 0.97) return null
  const lateral = (q) =>
    (q.z - edge.from.z) * edge.dx - (q.x - edge.from.x) * edge.dz
  const side = first * (Math.sign(lateral(p) * alignment) || 1)
  const radius = 4.6,
    offset = Math.abs(lateral(p))
  const e =
    side * Math.asin(Math.sin(p.angle - edge.angle) * Math.sign(alignment))
  const alpha = Math.acos((1 + Math.cos(e) - (offset + 1.35) / radius) / 4)
  if (!(alpha > e && alpha < Math.PI / 2)) return null
  const plan = [],
    points = [{ x: p.x, z: p.z }]
  // Test the whole body against both curbs as well as street furniture.
  const clear = (q) =>
    Math.abs(lateral(q)) +
      1.38 * Math.abs(Math.sin(q.angle - edge.angle)) +
      1.02 <=
      edge.width / 2 && free(q)
  let q = p
  for (const [gear, angle] of [
    [first, alpha - e],
    [-first, Math.PI - 2 * alpha],
    [first, alpha],
  ]) {
    const left = angle * radius
    const k = (gear * side) / radius
    q = advance(q, k, left, gear, clear, blocked)
    if (!q) return null
    plan.push({ k, left, gear })
    points.push({ x: q.x, z: q.z })
  }
  return { q, plan, points }
}

export function neighborhoodReturn(p, hit, dir, free, blocked) {
  let reverse
  for (const route of routes(hit, dir, p)) {
    const legs = centerline(p, hit, route)
    const turn =
      route.gear < 0 &&
      legs.at(-1).end > 18 &&
      (turnAround(p, hit.edge, free, blocked, 1) ||
        turnAround(p, hit.edge, free, blocked, -1))
    const starts = turn
      ? [
          { p: turn.q, route: { ...route, gear: 1 }, turn },
          { p, route },
        ]
      : [{ p, route }]
    for (const start of starts)
      for (const [bias, lead] of [
        [1, 5.6],
        [0, 4.7],
        [-0.85, 5.1],
      ]) {
        const result = steer(
          start.p,
          start.route,
          legs,
          free,
          blocked,
          bias,
          lead,
        )
        if (!result) continue
        if (start.route.gear < 0 && legs.at(-1).end > 25) {
          reverse ??= result
          break
        }
        if (start.turn) {
          result.plan.unshift(...turn.plan)
          result.points.unshift(...turn.points.slice(0, -1))
        }
        return result
      }
  }
  return reverse ?? null
}
