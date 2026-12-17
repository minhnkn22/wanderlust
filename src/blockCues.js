import { blockAt } from './blockGraph.js'
import { neighborhoodPath } from './blockReturn.js'
import { along } from './drivePath.js'
import { branchAt } from './townNetwork.js'
import { maneuvers } from './wayfinding.js'

export function onBranch(p) {
  const hit = branchAt(p.s, p.x, p.z, 1.8)
  if (hit && hit.d > hit.n.reach) return hit
}
// Trim the already-travelled part of a cached driving path. Project onto
// segments so a long block doesn't make the map skip the next corner early.
export function returnLine(p, { points, gate }) {
  const route = [...points, gate.n, along(gate.n.s)]
  let next = 1,
    nearest = Infinity
  for (let i = 1; i < route.length; i++) {
    const a = route[i - 1],
      b = route[i]
    const dx = b.x - a.x,
      dz = b.z - a.z
    const u = p.x - a.x,
      v = p.z - a.z
    const t = Math.min(
      1,
      Math.max(0, (u * dx + v * dz) / (dx * dx + dz * dz || 1)),
    )
    const d = (u - t * dx) ** 2 + (v - t * dz) ** 2
    if (d < nearest) {
      nearest = d
      next = i
    }
  }
  return [p.x, p.z, ...route.slice(next).flatMap((q) => [q.x, q.z])]
}

// The selected highway entrance can be several blocks away from the
// closest point on the highway. Both maps must continue from that entrance.
export function streetGuide(p, goal, dir, recovery) {
  const branch = onBranch(p)
  if (branch)
    return {
      name: branch.a.name || 'Local street',
      entries: branch.n.entries,
      station: branch.n.s,
      line: returnLine(p, { points: [p], gate: branch }),
    }
  const hit = blockAt(p.x, p.z, 1.8)
  if (!hit && !recovery?.gate) return
  const path = recovery?.gate
    ? recovery
    : neighborhoodPath(hit, Math.sign(goal?.s - p.s) || dir || 1, p)
  const name = (hit ? hit.edge.name : path?.gate.a.name) || 'Local street'
  if (!path) return { name }
  return {
    name,
    entries: path.gate.n.entries,
    station: path.gate.n.s,
    line: returnLine(p, path),
  }
}

// Use the same turn detector as the town planner. At a bent intersection
// the outbound road is the opposite approach, not the tangent of the
// rounded highway centreline. Extend into it so the final turn is detected.
export function blockCues(nav, p, dir, recovery) {
  if (!nav?.goal) return
  const guide = streetGuide(p, nav.goal, dir, recovery)
  if (!guide?.line) return
  nav.street = guide
  const delta = nav.goal.s - guide.station
  const outgoing = guide.entries?.find(
    (entry) => entry.dir === -Math.sign(delta),
  )
  const line = guide.line.slice(0, -2)
  const x = line.at(-2),
    z = line.at(-1)
  let d = 0
  for (let i = 2; i < line.length; i += 2)
    d += Math.hypot(line[i] - line[i - 2], line[i + 1] - line[i - 1])
  nav.total = d + Math.abs(delta)
  const road = outgoing?.name || 'Highway 1'
  if (outgoing && Math.abs(delta) > 10)
    line.push(
      x - 36 * Math.sin(outgoing.angle),
      z - 36 * Math.cos(outgoing.angle),
    )
  const describe = ({ kind, d: distance, after }) => {
    if (!after)
      return {
        kind,
        d: distance,
        label: recovery?.plan?.[0]?.gear < 0 ? 'Reverse' : 'Turn around',
      }
    let label = road
    if (after.d < d) {
      const arm = branchAt(guide.station, after.x, after.z, 2)
      label =
        arm?.a.name || blockAt(after.x, after.z, 2)?.edge.name || 'Local street'
    }
    return { kind, d: distance, label }
  }
  const turns = maneuvers(line, p.angle)
  nav.next = turns.length
    ? describe(turns[0])
    : { kind: 'straight', d, label: road }
  nav.then =
    turns[1] && turns[1].d - turns[0].d < 160 ? describe(turns[1]) : null
}
