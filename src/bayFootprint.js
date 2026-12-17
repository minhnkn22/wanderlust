// East/south metres, two independent rigid frames. The long dimension of the
// packing sheds is perpendicular to the street. +X runs out on the piles,
// +Z heads back down Cannery Row. References in lab/bayLandmarks.md.
import { localAt, worldAt } from './boarding.js'

export const rowPlan = {
  // West edge, southbound start (min Z), east edge, southbound end (max Z).
  works: [-35.6, -22.8, -9.4, 15.6],
  wharf: [9.4, -15.4, 89, 23.2],
  hotel: [-31, -106.5, -10.4, -24.6],
  lodge: [9.6, -120.9, 31.5, -61.2],
  north: [31.5, -120.9, 59.5, -100.5],
  south: [31.5, -82, 59.5, -61.2],
  office: [-35.6, -206, -10, -194.7],
  annex: [9.3, -195, 56, -138],
  exchange: [9.3, -247.6, 35, -195],
  turbine: [35, -232, 74, -206],
  foyer: [-37.2, -263.8, 35, -252.5],
  ocean: [-8.2, -290.8, 46, -263.8],
  tank: [0, -325, 35, -290.8],
  reef: [35, -313.4, 76, -291.5],
}
export const pinosPlan = {
  mast: [6.1, 5.54, 6.32, 5.76],
  keep: [-5.71, -4.62, 5.71, 1.74],
  porch: [-5.71, 1.74, 5.71, 4.62],
  shed: [4.8, 8.7, 10, 12.4],
  oil: [5.15, 14, 10.1, 18.3],
}

const frames = new WeakMap()
export function bayFrames(site) {
  if (!frames.has(site)) {
    const [x, z] = site.points.aquarium
    const angle = (34.2 * Math.PI) / 180
    const row = { ...worldAt({ x, z, angle }, -28.293, 234.593), angle }
    const [u, v] = site.points.light
    frames.set(site, { row, light: { x: u, z: v, angle: 1.17 } })
  }
  return frames.get(site)
}
const lots = Object.values(rowPlan),
  cottages = Object.values(pinosPlan)
function intersects(frame, plan, reach, x, z, r) {
  if (Math.abs(x - frame.x) > reach + r || Math.abs(z - frame.z) > reach + r)
    return false
  const [u, v] = localAt(frame, { x, z })
  for (const [l, a, h, b] of plan) {
    if (u > l - r && u < h + r && v > a - r && v < b + r) return true
  }
  return false
}
export function bayBlocked(site, x, z, r = 0) {
  const { row, light } = bayFrames(site)
  return (
    intersects(light, cottages, 23, x, z, r) ||
    intersects(row, lots, 330, x, z, r)
  )
}
