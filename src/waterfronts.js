import { localAt } from './boarding.js'
import { nodes } from './blockGraph.js'
import { townNodes } from './townNetwork.js'
import { layoutWaterfront } from './builder/waterfront.js'
import pack from './builder/waterfronts.json' with { type: 'json' }
import region from './builder/malibu.json' with { type: 'json' }
import { layoutSeafront } from './builder/seafront.js'
import { fairground } from './builder/fairground.js'
import cruz from './builder/cruzWaterfront.json' with { type: 'json' }
if (pack.version !== 1 || cruz.version !== 1)
  throw Error('Unknown waterfront format')
export const waterfronts = [...pack.sites, cruz].map((data) => {
  const anchor = nodes.find((n) => n.id === data.anchor)
  const n = townNodes.find((n) => n.id === data.entry)
  const a = n?.arms.find((a) =>
    data.armAngle != null
      ? Math.cos(a.angle - data.armAngle) > 0.98
      : Math.cos(a.angle - data.angle) < -0.98,
  )
  if (!anchor || !a) throw Error('Missing approach to ' + data.name)
  const site = Object.assign(
    layoutWaterfront(data, { ...anchor, angle: 0 }, region.terrace.menu),
    { approach: { n, a, d: a.length - 9, u: -1 } },
  )
  if (site.boardwalk) site.park = fairground(site.boardwalk, site.level)
  site.shops = layoutSeafront(site)
  site.seats.push(...site.shops.flatMap((s) => s.seats))
  return site
})
export function waterfrontAt(x, z) {
  for (const site of waterfronts) {
    if (
      Math.abs(x - site.street.x) + Math.abs(z - site.street.z) >
      2 * (site.spec.length + site.plaza[3])
    )
      continue
    const hit = site.at({ x, z })
    if (hit) return hit
  }
}

// Correct the narrow station cross section only within the mapped shore.
// Keep both beach shading and breakers in the same signed-distance field.
export function waterfrontShore(x, z) {
  for (const site of waterfronts) {
    if (site.link) {
      if (Math.abs(x - site.street.x) + Math.abs(z - site.street.z) > 2600)
        continue
      const [u, v] = localAt(site.street, { x, z })
      const road = v < 2 && site.link.locate({ x, z }, 40)
      if (road)
        return {
          base: road.height - 0.52,
          weight: Math.min(1, (site.link.half + 40 - road.distance) / 18),
          water: -500,
          sand: false,
          grade: true,
        }
      const beyond = Math.max(-v, site.plaza[0] - u, u - site.plaza[2])
      if (v < site.plaza[3] && beyond < 74)
        return {
          base: site.level - 0.52,
          weight: Math.min(1, (74 - beyond) / 48),
          water: v - site.beach.water,
          sand: false,
          grade: true,
        }
      const [a, b] = localAt(site.deck, { x, z })
      if (
        b > site.strand + 128 &&
        b < site.spec.length + 175 &&
        Math.abs(a) < 215
      )
        return {
          base: -4,
          weight: Math.min(
            1,
            (b - site.strand - 128) / 32,
            (site.spec.length + 175 - b) / 72,
            (215 - Math.abs(a)) / 50,
          ),
          water: b - site.strand,
          sand: true,
        }
      continue
    }
    const dx = x - site.deck.x,
      dz = z - site.deck.z
    if (Math.abs(dx) > 590 || Math.abs(dz) > 590) continue
    const [u, v] = localAt(site.street, { x, z })
    if (v < 1) continue
    const [a, b] = localAt(site.deck, { x, z })
    const edge = Math.max(0, Math.min(1, (270 - Math.abs(a)) / 92))
    const water = b - site.strand
    if (v >= site.plaza[1] - 5 && edge > 0) {
      // A bluff supporting the plaza, a shallow dry shelf and wet intertidal sand.
      const base = Math.min(
        site.level - 0.42,
        (site.level - 0.42) * Math.max(0, Math.min(1, (-b + 6) / 30)) +
          Math.max(-2.5, Math.min(1.85, -0.32 - water * 0.024)) +
          0.076 * Math.sin(a * 0.12 + b * 0.23),
      )
      return { base, weight: edge, water, sand: b > -24 }
    }
    if (v < site.plaza[1] && Math.abs(u) < site.alley * 0.5 + 12)
      return { base: site.grade(v) - 0.44, weight: 1, water, sand: false }
  }
}
