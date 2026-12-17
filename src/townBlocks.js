// Independent of scene loads. Contact, duplicate suppression and rendering
// use the same accepted rings, including those straddling a sector boundary.
import { blockAt, deckLevel, localIndex } from './blockGraph.js'
import { along, project } from './drivePath.js'
import { nearNodes, offshoot, stationIndex } from './townNetwork.js'
import pack from './data/townLots.json' with { type: 'json' }
import { nearestVista } from './stops.js'
import { nearestPad } from './lodges.js'

export function inParcel(b, x, z, radius = 0) {
  x -= b.x
  z -= b.z
  if (Math.abs(x) > b.extent + radius || Math.abs(z) > b.extent + radius)
    return false
  let inside = false
  const q = b.ring
  for (let k = 0, j = q.length - 1; k < q.length; j = k++) {
    const [u, v] = q[j],
      [a, d] = q[k],
      dx = a - u,
      dz = d - v
    if (d > z != v > z && x < u + ((z - v) * dx) / dz) inside = !inside
    if (radius > 0) {
      const t = Math.max(
        0,
        Math.min(1, ((x - u) * dx + (z - v) * dz) / (dx * dx + dz * dz)),
      )
      if ((x - u - t * dx) ** 2 + (z - v - t * dz) ** 2 < radius ** 2)
        return true
    }
  }
  return inside
}
export function edgePoints(b, spacing, visit) {
  for (let i = 0; i < b.ring.length; i++) {
    const [u, v] = b.ring[i],
      [x, z] = b.ring[(i + 1) % b.ring.length]
    const count = Math.max(1, Math.ceil(Math.hypot(x - u, z - v) / spacing))
    for (let j = 0; j < count; j++)
      if (
        visit(b.x + u + ((x - u) * j) / count, b.z + v + ((z - v) * j) / count)
      )
        return true
  }
  return false
}
function evaluate(lot) {
  let gap = Infinity,
    street
  const nearby = nearNodes(lot.s)
  const blocked = edgePoints(lot, 3, (x, z) => {
    const local = blockAt(x, z, 36)
    if (local) {
      const { edge, d, distance } = local
      const gapToCurb = distance - edge.width * 0.5
      if (gapToCurb < 1.12) return true
      if (gapToCurb + 7.4 < gap) {
        gap = gapToCurb + 7.4
        street = {
          x: edge.from.x + edge.dx * d,
          z: edge.from.z + edge.dz * d,
          s: local.s,
          angle: edge.angle,
          deck: deckLevel(edge, d),
        }
      }
    }
    const p = project(x, z, lot.s, 550)
    if (
      p.d < 8.75 ||
      (p.d < 45 && Math.abs(p.s - nearestPad(p.s)) < 35 && p.side > 0) ||
      (p.d < 74 && nearestVista(p.s, 54)) ||
      (p.side < 0 && p.d > p.coast)
    )
      return true
    if (p.d < gap) {
      gap = p.d
      street = along(p.s)
    }
    for (const n of nearby) {
      for (const a of n.arms) {
        const [d, u] = offshoot(n, a, x, z)
        if (d < 0 || d > a.length + 2) continue
        if (Math.abs(u) < a.width / 2 + 0.72) return true
        const near = Math.abs(u) - a.width / 2 + 7.4
        if (near < gap) {
          gap = near
          street = {
            x: n.x + a.dx * d,
            z: n.z + a.dz * d,
            angle: a.angle,
            s: n.s,
          }
        }
      }
    }
  })
  if (blocked || !street) return
  // Keep the perpendicular orientation stable at long facades.
  const extent = Math.max(...lot.ring.map(([u, v]) => Math.hypot(u, v)))
  const dx = lot.x - street.x,
    dz = lot.z - street.z
  const tangent = dx * Math.sin(street.angle) + dz * Math.cos(street.angle)
  street = {
    ...street,
    x: street.x + Math.sin(street.angle) * tangent,
    z: street.z + Math.cos(street.angle) * tangent,
  }
  return { ...lot, gap, street, extent }
}
export const townLots = pack.lots.map(evaluate).filter(Boolean)
export const nearLots = stationIndex(townLots)
const lotsAt = localIndex(
  townLots,
  (b) => [b.x - b.extent, b.z - b.extent, b.x + b.extent, b.z + b.extent],
  10,
)
export const townSectors = new Map()
for (const lot of townLots) {
  const i = Math.floor(lot.s / 600)
  if (!townSectors.has(i)) townSectors.set(i, [])
  townSectors.get(i).push(lot)
}
export function lotHit(x, z, r, s) {
  return lotsAt(x, z).some((b) => inParcel(b, x, z, r))
}
export function replacedBuilding(x, z, w, d, yaw, s) {
  const cr = Math.cos(yaw),
    sn = Math.sin(yaw)
  const reach = Math.hypot(w, d) * 0.5
  const nodes = nearNodes(s)
  const lots = nearLots(s).filter(
    (b) =>
      Math.abs(x - b.x) < b.extent + reach &&
      Math.abs(z - b.z) < b.extent + reach,
  )
  if (!nodes.length && !lots.length && !blockAt(x, z, 45)) return false
  for (const b of lots) {
    if (inParcel(b, x, z)) return true
    for (const [u, v] of b.ring) {
      const a = b.x + u - x,
        h = b.z + v - z
      if (
        Math.abs(a * cr - h * sn) < w / 2 &&
        Math.abs(a * sn + h * cr) < d / 2
      )
        return true
    }
  }
  const ring = [
    [-1, -1],
    [-1, 1],
    [1, 1],
    [1, -1],
  ].map(([k, l]) => [
    (k * w * cr + l * d * sn) / 2,
    (l * d * cr - k * w * sn) / 2,
  ])
  return edgePoints({ x, z, ring }, 3, (a, b) => {
    if (blockAt(a, b, 1.5) || lotHit(a, b, 0.2, s)) return true
    if (lots.some((l) => inParcel(l, a, b, 0.2))) return true
    for (const n of nodes)
      for (const arm of n.arms) {
        const [t, u] = offshoot(n, arm, a, b)
        if (t >= 0 && t < arm.length && Math.abs(u) < arm.width / 2 + 0.7)
          return true
      }
    return false
  })
}
