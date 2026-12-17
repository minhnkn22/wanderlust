// The route stays in the original station frame. Arms branch off the
// unsmoothed intersection, even where the car follows a rounded turn.
import bayStop from './builder/bayStops.json' with { type: 'json' }
import book from './data/roadbook.json' with { type: 'json' }
import grid from './data/blockNetwork.json' with { type: 'json' }
import road from './data/townStreets.json' with { type: 'json' }
import { length, rawPoint } from './drivePath.js'
import { nearestPad } from './lodges.js'
import { nearestVista } from './stops.js'
import { routeContext } from './roadContext.js'
const survey = routeContext(book, length)
export function junctions(pack, point, roadAt, clear = () => true) {
  if (pack.version !== 1) throw Error('Unknown intersection survey version')
  const ids = new Set()
  const list = pack.crossings
    .map((n) => {
      if (
        !n.id ||
        ids.has(n.id) ||
        ![n.s, n.x, n.z].every(Number.isFinite) ||
        !n.arms.length
      )
        throw Error('Bad intersection ' + n.id)
      ids.add(n.id)
      const entries = [1, -1].map((dir) => {
        const [x, z] = point(n.s - 26 * dir)
        return {
          dir,
          angle: Math.atan2(n.x - x, n.z - z),
          name: roadAt(n.s - dir * 34)[3] || n.street,
          width: 12.76,
        }
      })
      const arms = n.arms.map((a) => {
        if (
          !Number.isFinite(a.angle) ||
          !(a.width > 0 && a.width < 30 && a.length >= 8 && a.length <= 150)
        )
          throw Error('Bad arm ' + n.id)
        return { ...a, dx: -Math.sin(a.angle), dz: -Math.cos(a.angle) }
      })
      return {
        ...n,
        arms,
        entries,
        bend: Math.cos(entries[0].angle - entries[1].angle) > -0.64,
        reach: Math.max(9, ...arms.map((a) => a.width * 0.5 + 3.2)),
      }
    })
    .filter(clear)
    .sort((a, b) => a.s - b.s)
  return list
}
export const townNodes = junctions(
  road,
  rawPoint,
  survey.road,
  (n) =>
    Math.abs(n.s - nearestPad(n.s)) > 49 &&
    !nearestVista(n.s, 80) &&
    n.s > 550 &&
    length - n.s > 600,
)
// Some mapped intersections occur before the nominal 80 m branch
// limit. Shorten only the runtime approach, preserving the source survey.
for (const v of grid.nodes) {
  if (v.crossing == null) continue
  const arm = townNodes.find((n) => n.id === v.crossing)?.arms[v.arm]
  if (!arm) throw Error('Missing gate ' + v.id)
  arm.connected = true
  if (v.length == null) continue
  if (v.length < 8 || v.length > arm.length + 0.1)
    throw Error('Bad gate length ' + v.id)
  arm.length = v.length
}
export function stationIndex(items) {
  const buckets = new Map()
  for (const node of items) {
    const k = Math.floor(node.s / 100)
    for (let i = k - 2; i <= k + 2; i++) {
      if (!buckets.has(i)) buckets.set(i, [])
      buckets.get(i).push(node)
    }
  }
  const none = []
  return (s) => buckets.get(Math.floor(s / 100)) || none
}
// Through byways render their own pavement, so register a shared mouth for
// collision, guardrails, yielding and turns without adding duplicate curb bays.
export const scenicJunctions = junctions(
  {
    version: 1,
    crossings: [bayStop].map((site) => {
      const [x, z] = rawPoint(site.station)
      const [dx, dz] = site.approach
      return {
        id: site.gateway,
        s: site.station,
        x,
        z,
        cross: site.street,
        street: 'Highway 1',
        arms: [
          {
            name: site.street,
            angle: Math.atan2(-dx, -dz),
            length: 55,
            width: 9,
            connected: true,
          },
        ],
      }
    }),
  },
  rawPoint,
  survey.road,
)
export const nearNodes = stationIndex([...townNodes, ...scenicJunctions])
export function crossingAt(s, pad = 0) {
  for (const n of nearNodes(s)) if (Math.abs(s - n.s) < pad + n.reach) return n
}
// Sidewalk and traffic use a common XZ projection. Positive distance moves
// away from the intersection. Offset is positive to the right of that heading.
export function offshoot(n, a, x, z) {
  const dx = x - n.x,
    dz = z - n.z
  return [dx * a.dx + dz * a.dz, dz * a.dx - dx * a.dz]
}
// Centre of a parallel parking row in the arm's lateral frame. Keep the
// same reserved space for the approach planner and the seeded street cars.
export function curbOffset(a, block = false) {
  return a.width >= (a.median ? 11.9 : block ? 10.4 : 10.5)
    ? a.width * 0.5 - 1.24
    : null
}
export function branchAt(s, x, z, margin = 0) {
  for (const n of nearNodes(s)) {
    if (Math.abs(n.x - x) > 115 || Math.abs(n.z - z) > 115) continue
    for (const a of n.arms) {
      const [d, u] = offshoot(n, a, x, z)
      if (d > 0 && d < a.length && Math.abs(u) < a.width / 2 + margin)
        return { n, a, d, u }
    }
  }
}

// The through car follows a rounded path at a bend. The opposite curb
// follows the straight street into its zebra crossing. Blend the two well
// before the next row of street furniture.
export function straightCorner(node, side) {
  if (!node?.bend || node.arms.length !== 2) return false
  return (
    side !== Math.sign(Math.sin(node.entries[1].angle - node.entries[0].angle))
  )
}
export function cornerRow(node, s, original) {
  const dir = s < node.s ? 1 : -1
  const bearing = node.entries.find((e) => e.dir === dir).angle
  const dx = -Math.sin(bearing),
    dz = -Math.cos(bearing)
  const distance = Math.abs(s - node.s)
  const t = Math.max(0, Math.min(1, (distance - 18) / 8))
  const blend = t * t * (3 - 2 * t)
  const start = Math.max(8.65, distance)
  return (w, h) => {
    const [x, y, z] = original(w, h)
    const a = node.x + dx * start + dz * dir * w
    const b = node.z + dz * start - dx * dir * w
    return [a + (x - a) * blend, y, b + (z - b) * blend]
  }
}
export function cornerOffset(n, x, z) {
  const a = x - n.x,
    b = z - n.z
  for (const entry of n.entries) {
    const dx = -Math.sin(entry.angle),
      dz = -Math.cos(entry.angle)
    const d = a * dx + b * dz
    if (d < 8.65 || d > 21) continue
    const u = (a * dz - b * dx) * entry.dir
    if (straightCorner(n, Math.sign(u))) return Math.abs(u)
  }
}
