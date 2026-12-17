// Keep terrain, contacts and the walking destinations independent of WebGL.
import { cliff as c } from './cliffRoute.js'
import { bay } from './bayRoute.js'
import bayLots from './builder/bayHouses.json' with { type: 'json' }
import { localIndex } from './blockGraph.js'
import { bayBlocked } from './bayFootprint.js'
import { chain } from './cliffRoute.js'
import { lightBlocked } from './cliffFootprint.js'
import { cliffTrunks } from './cliffRoots.js'
import { inParcel } from './townBlocks.js'
import lots from './builder/cliffHouses.json' with { type: 'json' }
const hotel = lots.lots.find((b) => b.tower)
const clamp = (t) => Math.max(0, Math.min(1, t))
function prepare(c) {
  const seats = c.tour.seats.map((d) => {
    const p = c.world(d, c.seaSide * 8.3)
    return {
      ...p,
      angle: p.angle - (c.seaSide * Math.PI) / 2,
      d,
      pier: true,
      sunset: true,
      cam: p.angle - (c.seaSide * Math.PI) / 2,
    }
  })
  const cliffStops = c.tour.stops.map((q) => {
    const { spot, id, d } = q
    const [dx, dz] = spot
    const [ox, oz] = c.points[q.offsetFrom] ?? [0, 0]
    const aim = dz == null ? c.at(d, dx) : { x: ox + dx, z: oz + dz }
    const target = q.view ?? c.points[id]
    return {
      ...q,
      siteId: c.id,
      x: aim.x + c.anchor.x,
      z: aim.z + c.anchor.z,
      angle: target
        ? Math.atan2(aim.x - target[0], aim.z - target[1])
        : aim.angle - (c.seaSide * Math.PI) / 2,
    }
  })

  c.stops = cliffStops
  c.seats = seats
  c.trails = cliffStops
    .filter((v) => v.trail)
    .map((v) => {
      const p = c.at(v.d),
        q = c.local(v)
      return chain([[p.x, p.z], ...v.via, [q.x, q.z]])
    })
}
export const coastalRoutes = [c, bay]
coastalRoutes.forEach(prepare)
export const cliffStops = c.stops,
  cliffSeats = c.seats
const seats = coastalRoutes.flatMap((s) => [
  ...s.seats,
  ...(s.park?.picnics ?? []).flatMap(([x, z]) =>
    [-1, 1].map((dir) => ({
      x: x + s.anchor.x,
      z: z + s.anchor.z + dir * 0.825,
      angle: dir === 1 ? 0 : Math.PI,
      cam: dir === 1 ? 0 : Math.PI,
      pier: true,
      picnic: true,
      sunset: true,
    })),
  ),
])
const buildings = localIndex(
  bayLots.lots,
  (h) => [h.x - h.extent, h.z - h.extent, h.x + h.extent, h.z + h.extent],
  1,
  38,
)

export function cliffSeat(p) {
  let seat,
    near = 1.7
  for (const q of seats) {
    const d = Math.hypot(p.x - q.x, p.z - q.z)
    if (d < near) {
      near = d
      seat = q
    }
  }
  return seat && { ...seat }
}
// Fade out the far-field elevation and planting below the higher-resolution
// triangulated headland. Leave the neighboring downtown link and pier alone.
export function cliffCover(x, z) {
  const u = x - bay.anchor.x,
    v = z - bay.anchor.z
  if (bay.inside(u, v, 1700)) {
    // The buffered bounds are only a broad phase. Lower the base surface
    // under the replacement mesh, never under unrelated inland highway cells.
    if (v < -1400) {
      const margin = bay.shore(u, v)
      if (margin < -55) return
      const weight = clamp((-v - 1400) / 300) * clamp((margin + 55) / 45)
      return weight > 0 ? { weight, y: -6 } : undefined
    }
    const a = bay.roadAt(u, v)
    if (a.dist < 180 && a.d > 6) {
      const w = clamp((a.d - 6) / 16) * clamp((180 - a.dist) / 120)
      if (w > 0) return { weight: w, y: bay.profile(a.d) - 1.8 }
    }
  }
  x -= c.anchor.x
  z -= c.anchor.z
  if (z < 153 || x > 970 || x < -2600) return
  if (z < 685) {
    if (x < -210 || x > 180) return
    const q = c.link.nearest(x, z)
    const w = clamp((z - 154) / 25) * clamp((160 - q.dist) / 65)
    if (w > 0) return { weight: w, y: c.link.level(q.d) - 0.48 }
    return
  }
  const weight =
    clamp((z - 685) / 48) * clamp((968 - x) / 44) * clamp((x + 2560) / 150)
  if (weight > 0) return { weight, y: -5 }
}
export function cliffAt(X, Z) {
  for (const route of coastalRoutes) {
    const x = X - route.anchor.x,
      z = Z - route.anchor.z
    if (!route.inside(x, z, 366)) continue
    const hit = locate(route, X, Z)
    if (hit) return { ...hit, site: route }
  }
}
function locate(c, X, Z) {
  if (!c.link) {
    const x = X - c.anchor.x,
      z = Z - c.anchor.z
    const q = c.roadAt(x, z)
    if (q.d < 10 || q.dist > 355) return
    const across = q.u * c.seaSide
    const trail = q.dist > 6 && c.trails.some((t) => t.nearest(x, z).dist < 12)
    if (
      (across < -10 ||
        q.dist > (c.tour.accessDepth ?? 105) ||
        (q.d < 4500 && q.dist > 10)) &&
      !trail
    )
      return
    if (q.dist > 9 && c.shore(x, z) < 0.8) return
    return surface(c, q, x, z, trail)
  }
  const x = X - c.anchor.x,
    z = Z - c.anchor.z
  if (x < -2090 || x > 943 || z < 177 || z > 2410) return
  if (z < 1050 && x > -97) {
    const l = c.link.nearest(x, z)
    if (
      l.d >= c.link.begin - 1 &&
      l.dist < 10 &&
      (l.d < c.link.length - 12 || l.dist < c.roadAt(x, z).dist)
    )
      return {
        ...l,
        x,
        z,
        link: true,
        height: c.link.level(l.d) + (l.dist > 4.5 ? 0.115 : 0),
      }
  }
  if (z < 670) return
  const q = c.roadAt(x, z)
  if (q.dist > 200 || q.u > 10 || (q.d === 0 && q.dist > 10)) return
  if (q.dist > 9 && c.shore(x, z) < 0.6) return
  return surface(c, q, x, z)
}
function surface(c, q, x, z, trail = false) {
  const walk = q.u * c.seaSide > 0 ? 8.62 : 7.24
  const grade = c.profile(q.d) + (q.dist > 4.48 ? 0.115 : 0)
  const h =
    q.dist > walk
      ? grade + (c.terrainHeight(x, z) - grade) * clamp((q.dist - walk) / 0.9)
      : grade
  return { ...q, x, z, height: h, trail }
}
export function cliffClear(hit, r) {
  const { x, z, u, dist, link, site: c } = hit
  if (r > 0.5) return dist < 5.45 - r
  const blocked = c === bay ? bayBlocked : lightBlocked
  if (r <= 0.13) return !blocked(c, x, z, r)
  if (link) return dist < 9.2 - r
  if (
    (!hit.trail && u * c.seaSide < -9.2 + r) ||
    blocked(c, x, z, r) ||
    c.park?.picnics.some(
      ([u, v]) => Math.abs(u - x) < 1.08 + r && Math.abs(v - z) < 0.94 + r,
    ) ||
    (c === bay
      ? dist > 7 && buildings(x, z).some((h) => inParcel(h, x, z, r))
      : hotel && inParcel(hotel, x, z, r))
  )
    return false
  if (
    dist > 9 &&
    cliffTrunks(c).some((q) => (q.x - x) ** 2 + (q.z - z) ** 2 < (q.r + r) ** 2)
  )
    return false
  return !c.seats.some(
    (q) =>
      Math.abs(q.d - hit.d) < 1.15 + r &&
      Math.abs(u - c.seaSide * 8.3) < 0.28 + r,
  )
}
