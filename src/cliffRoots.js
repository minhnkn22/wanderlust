// Field coordinates are estimates from aerial canopy, in the street frame.
// Keep roots stable across detail modes, list order and scene rebuilds.
import source from './builder/cliffTrees.json' with { type: 'json' }
import { localIndex } from './blockGraph.js'
import { inParcel } from './townBlocks.js'
import { rand } from './geometry.js'

const cache = new WeakMap()
const empty = { version: 1, roots: [], wind: [1, 0], seed: 1 }
const profile = (site) => site.grove ?? (site.id === source.id ? source : empty)

const fields = new WeakMap()

// All buffers share a source. Check moving a route control or building corner
// here, even when the candidates were baked against an older survey.
export function plantingClear(site) {
  if (fields.has(site)) return fields.get(site)
  const lots = site.houses?.lots ?? []
  const nearby = localIndex(
    lots,
    ({ x, z, extent }) => [x - extent, z - extent, x + extent, z + extent],
    6,
  )
  const trails = []
  for (const stop of site.tour?.stops ?? []) {
    if (!stop.trail || !stop.via?.length) continue
    const start = site.at(stop.d, 0)
    const route = [[start.x, start.z], ...stop.via, stop.spot]
    for (let i = 1; i < route.length; i++) {
      const [x, z] = route[i - 1],
        dx = route[i][0] - x,
        dz = route[i][1] - z
      trails.push({ x, z, dx, dz, len2: dx * dx + dz * dz || 1 })
    }
  }
  const clear = (x, z, r = 0) => {
    if (nearby(x, z).some((b) => inParcel(b, x, z, r + 1))) return false
    for (const p of trails) {
      const a = x - p.x,
        b = z - p.z,
        t = Math.max(0, Math.min(1, (a * p.dx + b * p.dz) / p.len2))
      if ((a - t * p.dx) ** 2 + (b - t * p.dz) ** 2 < (r + 2) ** 2) return false
    }
    return true
  }
  fields.set(site, clear)
  return clear
}

export function planTrunks(site, pack) {
  if (
    pack.version !== 1 ||
    !Array.isArray(pack.roots) ||
    !Number.isSafeInteger(pack.seed) ||
    !Array.isArray(pack.wind) ||
    pack.wind.length !== 2 ||
    !pack.wind.every(Number.isFinite) ||
    !(Math.hypot(...pack.wind) > 0)
  )
    throw Error('Invalid coastal canopy')
  const trunks = []
  const clear = plantingClear(site),
    side = site.seaSide ?? -1
  const cuts = (site.cuts ?? []).map((a) => ({
    ...a,
    c: Math.cos(a.angle),
    s: Math.sin(a.angle),
  }))
  for (const [x, z] of [...pack.roots].sort(
    ([x, z], [u, v]) => x - u || z - v,
  )) {
    if (!Number.isFinite(x + z)) throw Error('Invalid root position')
    const { u, dist, d } = site.roadAt(x, z)
    const shore = site.shore(x, z)
    if (
      Math.abs(u) < (pack.setback ?? 10) ||
      dist > (pack.maxDepth ?? 240) ||
      !clear(x, z, 3) ||
      shore < 3
    )
      continue
    if (
      cuts.some((a) => {
        const dx = x - a.x,
          dz = z - a.z,
          c = a.c,
          s = a.s
        return (
          Math.abs(dx * c - dz * s) < 7.3 && Math.abs(dx * s + dz * c + 46) < 51
        )
      })
    )
      continue
    if (trunks.some((p) => (p.x - x) ** 2 + (p.z - z) ** 2 < 38)) continue
    const seed =
      Math.imul(Math.round(x * 10), 47807) ^
      Math.imul(Math.round(z * 10), 191861) ^
      pack.seed
    const rng = rand(seed),
      coastal = u * side > 0,
      oak = d < (pack.broadleafUntil ?? 0),
      h = oak
        ? 7.2 + 6 * rng()
        : (coastal ? 6.5 : 9.8) + rng() * (coastal ? 4.2 : 6)
    trunks.push({
      x,
      z,
      h,
      r: h * 0.034,
      shore,
      seed,
      wind: pack.wind,
      oak,
      exposure: pack.exposure ?? 1,
      dist,
    })
  }
  return trunks
}
export function cliffTrunks(site) {
  if (!cache.has(site)) cache.set(site, planTrunks(site, profile(site)))
  return cache.get(site)
}

// Narrow flowering fans alternating with scrub and open viewing gaps.
// A rejected root never transfers its random stream to the next patch.
export function planVerge(site) {
  const patches = []
  const pack = profile(site)
  const side = site.seaSide ?? -1,
    clear = plantingClear(site)
  const exclusions = Object.entries(
    pack.exclusions ?? { light: 23, statue: 7, lookout: 7 },
  )
  let last = 0
  for (const [a, b, density, bloom] of pack.bands ?? []) {
    if (!(
      a >= last &&
      b > a &&
      b <= site.length &&
      density >= 0 &&
      density <= 1 &&
      bloom >= 0 &&
      bloom <= 1
    ))
      throw Error('Invalid verge band')
    last = b
  }
  for (let k = 0; k * 2.15 < site.length; k++) {
    const r = rand(pack.seed + Math.imul(15773, k)),
      d = (k + r()) * 2.15
    if (d < 35 || d > site.length - 6) continue
    const band = pack.bands?.find(([a, b]) => a <= d && d < b)
    if (pack.bands && (!band || r() > band[2])) continue
    const wild =
      Math.sin(0.028 * d) +
      Math.sin(0.173 * d) * 0.52 +
      Math.sin(0.56 * d) * 0.42
    if (wild < -0.53) continue
    for (const off of [0, 3, 7, 14, 25]) {
      if (off && r() > 0.58) continue
      const u =
        side * (10 + off + r() * (off ? Math.min(off, 6) : band ? 2.4 : 1.4))
      const { x, z, angle } = site.at(d, u)
      const verge = site.roadAt(x, z)
      if (side * verge.u < 9.7 || !clear(x, z, band ? 2.8 : 1.9)) continue
      const lip = site.shore(x, z)
      if (lip < 2.05) continue
      if (
        exclusions.some(([key, radius]) => {
          const p = site.points[key]
          return p && (x - p[0]) ** 2 + (z - p[1]) ** 2 < radius ** 2
        })
      )
        continue
      const seed = Math.floor(r() * 2 ** 32)
      const flower = band
        ? r() < (off === 0 ? 1 : 0.81) * band[3]
        : off < 6 && Math.sin(0.112 * d) + r() > 0.61
      patches.push({
        x,
        z,
        angle,
        seed,
        flower,
        bank: flower && band ? Math.min(2.8, lip * 0.69, verge.dist - 8.75) : 0,
        main: off === 0,
      })
    }
  }
  return patches
}
