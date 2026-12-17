// Static layers in local metres. The plaza and piers may have different
// bearings. The beach frame follows the local shoreline, +Z into the sea.
import { worldAt, localAt } from '../boarding.js'
import { wharfWidth } from './wharf.js'
import { ramp } from '../swell.js'
import { rand } from '../geometry.js'

export const datum = -0.32
export const maxShoreSpans = 24
const clamp = (x, a, b) => Math.max(a, Math.min(x, b))

// Columns correspond to buildBents and publicWharf's support lines.
// Use the full structure at both detail levels to preserve saved walks.
export function supportRows(spec) {
  const rows = []
  const half = spec.width / 2
  for (let z = 0; z < spec.length; z += 5) {
    const cols = []
    const radius = wharfWidth(spec, z) / 2
    const n = half > 10 ? 6 : 2
    for (let k = 1; k < n; k++) cols.push(half * ((2 * k) / n - 1))
    for (const side of [-1, 1]) {
      cols.push(side * (half - 0.27))
      for (let x = half + 4.25; x < radius - 1.9; x += 4.55) cols.push(x * side)
    }
    rows.push(cols)
  }
  return rows
}
export function planStrand(site) {
  const { beach, street, plaza, deck, spec } = site
  const {
    water,
    ends: [left, right],
  } = beach
  if (beach.inland) {
    const [west, east, north] = beach.inland
    if (!(west < east && north < 0) || !beach.inland.every(Number.isFinite))
      throw Error('Invalid inland area ' + site.id)
  }
  if (
    beach.river &&
    (!beach.inland ||
      beach.river.length < 2 ||
      beach.river.some(
        ([x, z], i) =>
          !Number.isFinite(x + z) ||
          (i && x === beach.river[i - 1][0] && z === beach.river[i - 1][1]),
      ))
  )
    throw Error('Invalid estuary ' + site.id)
  const frame = site[beach.frame]
  const { line = [] } = beach
  if (
    line.length === 1 ||
    line.length > maxShoreSpans + 1 ||
    line.some(
      ([u, v], i) =>
        !Number.isFinite(u) ||
        !Number.isFinite(v) ||
        (i > 0 && u <= line[i - 1][0]),
    )
  )
    throw Error('Invalid shoreline ' + site.id)
  if (
    !beach.ramps?.length ||
    beach.ramps.some(
      (u, i) =>
        !Number.isFinite(u) ||
        beach.ramps.some((v, j) => i !== j && Math.abs(v - u) < 5),
    )
  )
    throw Error('Invalid ramps ' + site.id)
  function shore(x) {
    if (!line.length) return water
    let k = 1
    while (k < line.length - 1 && line[k][0] < x) k++
    const [a, b] = line[k - 1],
      [c, d] = line[k]
    return b + (d - b) * clamp((x - a) / (c - a), 0, 1)
  }
  if (
    !frame ||
    !(right > left && Number.isFinite(water)) ||
    !beach.ramps.length
  )
    throw Error('Invalid beach ' + site.id)
  const rows = supportRows(spec)
  const gates = beach.ramps.map((x) => {
    if (!(x > plaza[0] + 2.5 && x < plaza[2] - 2.5))
      throw Error('Ramp outside plaza')
    const z = plaza[3],
      width = 4.6
    const depth = Math.min(
      clamp(6.4 * site.level, 28, 47),
      beach.frame === 'street' ? shore(x) - z - 17 : Infinity,
    )
    const toe = worldAt(street, x, z + depth)
    const [a, b] = localAt(frame, toe)
    const end = datum + 0.023 * (shore(a) - b) + 0.16
    if (!(a > left && a < right && shore(a) > b + 12 && depth > 14))
      throw Error('Ramp outside sand ' + site.id)
    const rise = (d) => site.level + (end - site.level) * clamp(d / depth, 0, 1)
    return { x, z, width, depth, base: end, toe, a, b, rise }
  })
  function base(x, z) {
    const q = z - shore(x)
    const relief =
      0.098 * Math.sin(x * 0.18 + z * 0.22) +
      0.064 * Math.cos(x * 0.064 - z * 0.28)
    const berm =
      0.7 *
      ramp(36, 67, -q) *
      (0.5 + 0.5 * Math.cos(x * 0.13 + Math.sin(z * 0.33)) ** 2)
    let y = datum - q * 0.023 + (0.16 + relief) * ramp(0, 16, -q) + berm
    // Deepen the trough beyond the swash so the wading pose gives way
    // to swimming without standing on an invisible shallow shelf.
    if (q > 0) y = datum - Math.min(3.68, q * 0.093 + 1.12 * ramp(0, 7, q))
    for (const g of gates) {
      const d = Math.hypot(x - g.a, z - g.b)
      if (d < 14) y = g.base + (y - g.base) * ramp(7, 14, d)
    }
    return Math.min(y, site.level - 0.52)
  }
  const props = []
  const point = (x, z) => worldAt(frame, x, z)
  function free(x, z, r = 0.31) {
    if (
      x < left + r ||
      x > right - r ||
      z > shore(x) + 48 - r ||
      z < Math.min(water, shore(x)) - 100 + r
    )
      return false
    const p = point(x, z)
    const [u, v] = localAt(street, p)
    if (v < plaza[3] + r + 0.22) return false
    for (const g of gates)
      if (Math.abs(u - g.x) < g.width * 0.5 + r && v < g.z + g.depth + r + 0.17)
        return false
    const [a, b] = localAt(deck, p)
    if (
      b < 0 &&
      b > -site.landing[1] - r - 0.2 &&
      Math.abs(a) < site.landing[0] + r + 0.22
    )
      return false
    if (b > -0.98 && b < spec.length + 1) {
      const k = Math.max(0, Math.round(b / 5))
      const row = rows[k]
      if (row && Math.abs(b - k * 5) < 0.33 + r) {
        for (const col of row)
          if (Math.hypot(a - col, b - k * 5) < 0.31 + r) return false
        const lean = Math.abs(a) - spec.width * 0.5 + 0.27
        if (k > 0 && k % 5 === 0 && lean > 0.2 && lean < 2.4) return false
      }
    }
    for (const prop of props) {
      if (
        Math.abs(x - prop.x) < prop.w + r &&
        Math.abs(z - prop.z) < prop.d + r
      )
        return false
    }
    return true
  }
  const r = rand(Math.floor(site.s))
  // Preserve the clear foreshore and the ramp approaches. Reserve each
  // stand and its steps, and only the central pole of each parasol.
  for (let x = left + 14; x < right - 12; x += 17 + r() * 16) {
    const tower =
      x - left > 32 && !props.some((p) => p.tower && Math.abs(p.x - x) < 168)
    const z = shore(x) - (tower ? 34 + r() * 5 : 25 + r() * 26)
    if (!free(x, z, tower ? 5 : 2)) continue
    const p = point(x, z)
    if (Math.abs(localAt(deck, p)[0]) < 32) continue
    const [u, v] = localAt(street, p)
    if (gates.some((g) => Math.abs(g.x - u) < 8 && v < g.z + g.depth + 11))
      continue
    props.push({
      x,
      z,
      tower,
      w: tower ? 3.65 : 0.108,
      d: tower ? 2.31 : 0.108,
      seed: Math.floor(r() * 1e6),
    })
  }
  // A narrow route DEM may end before a long seaside approach. Raise only
  // that missing inland strip and leave a channel along the mapped river.
  function inland(x, z) {
    if (!beach.inland) return
    const [west, east, north] = beach.inland
    const reach = Math.max(-west, east, -north) + 300
    if (Math.abs(x - street.x) > reach || Math.abs(z - street.z) > reach) return
    const [u, v] = localAt(street, { x, z })
    if (v > plaza[3] || u < west - 165 || u > east + 165 || v < north - 120)
      return
    const edge = Math.min(u - west, east - u, v - north)
    const weight = ramp(-120, -6, edge + Math.sin(u * 0.052 + v * 0.061) * 9.6)
    if (!weight) return
    const line = beach.river ?? []
    let channel = 300
    for (let i = 1; i < line.length; i++) {
      const [x0, z0] = line[i - 1],
        dx = line[i][0] - x0,
        dz = line[i][1] - z0
      const t = clamp(
        ((u - x0) * dx + (v - z0) * dz) / (dx * dx + dz * dz),
        0,
        1,
      )
      channel = Math.min(channel, Math.hypot(u - x0 - t * dx, v - z0 - t * dz))
    }
    const slope = ramp(0, -north, -v)
    const berm =
      1.62 * Math.cos(0.034 * u + 0.012 * v) + 1.58 * Math.sin(0.041 * v)
    const bank = site.level - 0.52 + slope * (7.7 + berm) + 0.17 * berm
    const river = ramp(8, 39, channel)
    return { height: -3.8 + (bank + 3.8) * river, channel, weight }
  }
  const center = point((left + right) / 2, water)
  return {
    site,
    frame,
    water,
    shore,
    inland,
    left,
    right,
    base,
    gates,
    gate: gates[0],
    free,
    point,
    props,
    rows,
    center,
    bounds: (right - left) / 2 + 210,
  }
}
