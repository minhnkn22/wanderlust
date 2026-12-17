import chapter from './builder/malibu.json' with { type: 'json' }
// Pure route geometry. Off-road excursions stay anchored to their highway
// entrance while the character moves in the same world as the car.
import data from './data/reserves.json' with { type: 'json' }
import { worldAt } from './boarding.js'
export function compileParks(data, stops) {
  const keys = new Set()
  return data.map(({ id, station, reserve: r }) => {
    const site = stops.find((v) => v.id === id)
    if (
      !site ||
      site.station !== station ||
      keys.has(id) ||
      !['summit', 'beach', 'arch', 'stack', 'inn'].includes(site.trail) ||
      !r.path.length ||
      r.step <= 0 ||
      r.path.some((q) => q.length !== 2 || !q.every(Number.isFinite))
    )
      throw Error('Invalid reserve ' + id)
    keys.add(id)
    return {
      ...r,
      id,
      station,
      kind: site.trail,
      lodging: site.lodging,
      dolphins: site.dolphins,
      points: r.path.map(([x, z]) => ({ x, z })),
    }
  })
}
export const parks = compileParks(data, chapter.stops)
export function vistaPose(r) {
  return {
    angle: Math.atan2(-r.sea[0], -r.sea[1]) + (r.kind === 'summit' ? -0.48 : 0),
    pitch: ['summit', 'stack'].includes(r.kind)
      ? -0.21
      : r.kind === 'inn'
        ? 0.1
        : 0.04,
  }
}
export function parkBlocked(r, x, z, radius) {
  const end = r.points.at(-1)
  const u = (x - end.x) * r.sea[1] - (z - end.z) * r.sea[0]
  const v = (x - end.x) * r.sea[0] + (z - end.z) * r.sea[1]
  if (r.kind === 'inn')
    return (
      (Math.abs(u) < 15.5 + radius && v > 6.7 - radius && v < 21 + radius) ||
      (Math.abs(Math.abs(u) - 3.98) < 0.2 + radius &&
        Math.abs(v - 2.82) < 0.2 + radius)
    )
  if (r.kind === 'summit' || r.kind === 'stack')
    return Math.abs(u) < 7.2 + radius && Math.abs(v - 3.92) < 0.13 + radius
  return false
}
export const trailAt = (s) => parks.find((r) => Math.abs(s - r.station) < 53)
export const distance = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
export function trailPlan(r, p, along, back) {
  const entry = along(r.station)
  const nodes = [worldAt(entry, -15, 0), worldAt(entry, -19, 0), ...r.points]
  const closest = nodes.reduce((a, b) =>
    distance(p, a) < distance(p, b) ? a : b,
  )
  const k = nodes.indexOf(closest)
  const stops = back ? nodes.slice(0, k + 1).reverse() : nodes.slice(k)
  return stops.map((q) => ({
    ...q,
    bike:
      r.length > 1000 &&
      nodes.indexOf(q) >= 3 &&
      nodes.indexOf(q) < nodes.length - 18,
  }))
}
export function gridAt(r, x, z) {
  const u = (x - r.lo[0]) / r.step,
    v = (z - r.lo[1]) / r.step
  const edge = Math.min(u, v, r.nx - 1 - u, r.nz - 1 - v)
  if (edge <= 0) return null
  const i = Math.floor(u),
    j = Math.floor(v)
  return {
    index: r.offset + 3 * (j * r.nx + i),
    u: u - i,
    v: v - j,
    width: r.nx * 3,
    edge: edge * r.step,
  }
}
export function readGrid(grid, g, channel) {
  const { u, v, width } = g,
    k = g.index + channel
  return (
    (grid[k] * (1 - u) + grid[k + 3] * u) * (1 - v) +
    (grid[k + width] * (1 - u) + grid[k + width + 3] * u) * v
  )
}
export function parkDatum(s) {
  let level = 0
  for (const r of parks) {
    const a = Math.min(1, Math.max(0, (1060 - Math.abs(s - r.station)) / 610))
    const h = a * a * (3 - 2 * a) * r.base
    level += h
  }
  return level
}

// The reserve and ocean use road-relative heights. The broad DEM uses
// sea level. Preserve the reserve's absolute shoreline beyond its tile
// and put the outer shelf below the waves of a neighbouring viewpoint.
export function reserveBed(s, bed, side) {
  const drop = parkDatum(s)
  if (side > 0 || bed >= 0) return bed - drop
  const depth = Math.min(1, -bed / 3)
  const extra = Math.max(
    0,
    parkDatum(s - 475) - drop,
    parkDatum(s + 475) - drop,
  )
  return bed - drop - extra * depth * depth * (3 - 2 * depth)
}
