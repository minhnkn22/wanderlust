// Local metres and game seconds. Travelling waves enter from offshore. Their
// tangent drives both the foam ribbon and the rider's facing direction.
import { localIndex } from './blockGraph.js'
import { ramp } from './swell.js'
export const breakWidth = 134,
  breakPeriod = 30,
  waveCount = 4

export function surfBreak([x, z], t, u, k = 0) {
  const age = (((t / breakPeriod + k / waveCount) % 1) + 1) % 1
  const fade =
    ramp(0, 0.18, age) *
    ramp(1, 0.78, age) *
    ramp(breakWidth / 2, 36, Math.abs(u))
  const a = u * 0.085 + k * 2.13 + t * 0.37
  const b = u * 0.21 - k * 2.95 - t * 0.72
  const bend =
    (age - 0.5) * 102 + 1.51 * Math.sin(a) + 0.35 * Math.sin(b) - u * u * 0.001
  const slope =
    0.085 * 1.51 * Math.cos(a) + 0.21 * 0.35 * Math.cos(b) - 0.002 * u
  const dy =
    1.86 + 0.35 * Math.sin(k * 4.81) + 0.22 * Math.cos(a) + 0.135 * Math.cos(b)
  return {
    x: x + 0.985585 * u + 0.169182 * bend,
    z: z + 0.169182 * u - 0.985585 * bend,
    y: -0.32 + fade * dy,
    angle: -Math.PI / 2 - 0.17 + Math.atan(slope),
    fade,
    age,
  }
}

// Positive seaward in the same half-metre encoding as reserve shoreBytes.
// Rasterise the eastern-to-western trace with exact distances in a narrow
// band. A scan down each column toggles land on every crossing, so folds in
// a promontory and the recesses behind it keep their separate impact lines.
export function foamGrid(site, step = 2.5) {
  const { coast, anchor, seaSide = -1 } = site
  if (Math.abs(seaSide) !== 1) throw Error('Unknown shoreline orientation')
  const loX = Math.min(...coast.map((p) => p[0]))
  const loZ = Math.min(...coast.map((p) => p[1])) - 115
  const nx = Math.ceil((Math.max(...coast.map((p) => p[0])) - loX) / step) + 1
  const nz =
    Math.ceil((Math.max(...coast.map((p) => p[1])) + 115 - loZ) / step) + 1
  if (!(step > 0 && nx * nz < 8e6 && nx > 1 && nz > 1))
    throw Error('Invalid shore bounds')
  const data = new Uint8Array(nx * nz)
  // A north-facing shore counts crossings to +Z, the opposite of a
  // south-facing cliff. Reflect the scan index so both use the same fill.
  const north = seaSide > 0
  const crossing = Array.from({ length: nx }, () => [])
  const band = 64 / step
  for (let i = 1; i < coast.length; i++) {
    const x = (coast[i - 1][0] - loX) / step,
      z = (coast[i - 1][1] - loZ) / step
    const u = (coast[i][0] - loX) / step,
      v = (coast[i][1] - loZ) / step
    const dx = u - x,
      dz = v - z,
      l = dx * dx + dz * dz
    if (l < 1e-10) continue
    const x0 = Math.min(x, u),
      x1 = Math.max(x, u)
    const a = Math.max(0, Math.ceil(x0 - band)),
      b = Math.min(nx - 1, Math.floor(x1 + band))
    const c = Math.max(0, Math.ceil(Math.min(z, v) - band)),
      d = Math.min(nz - 1, Math.floor(Math.max(z, v) + band))
    for (let j = Math.ceil(x0); j < x1; j++) {
      const cut = z + ((j - x) * dz) / dx
      crossing[j].push(north ? nz - 1 - cut : cut)
    }
    for (let k = c; k <= d; k++)
      for (let j = a; j <= b; j++) {
        const s = j - x,
          t = k - z,
          f = Math.max(0, Math.min(1, (s * dx + t * dz) / l))
        const distance = (s - f * dx) ** 2 + (t - f * dz) ** 2
        if (distance < band * band) {
          const at = k * nx + j
          data[at] = Math.max(
            data[at],
            128 - Math.round(2 * step * Math.sqrt(distance)),
          )
        }
      }
  }
  for (let j = 0; j < nx; j++) {
    const cuts = crossing[j].sort((a, b) => a - b)
    for (let k = nz - 1; k >= 0; k--) {
      while (cuts.length && cuts.at(-1) > k) cuts.pop()
      const n = (north ? nz - 1 - k : k) * nx + j,
        value = data[n] || 1
      data[n] = cuts.length % 2 ? 256 - value : value
    }
  }
  return { data, nx, nz, step, lo: [anchor.x + loX, anchor.z + loZ] }
}

// The front lip, aerated wash and lee side are one ruled surface. Every
// cross-section uses the same clock, position and phase as a surfer.
export const section = [
  [8, 0.01, 0],
  [4, 0.13, 0.35],
  [2.5, 0.34, 0.24],
  [0.95, 0.795, 0.15],
  [0, 1, 0.9],
  [-0.32, 0.95, 0.82],
  [-1.7, 0.64, 0.38],
  [-4, 0.32, 0.16],
  [-9, 0.04, 0],
]

// Query the same mapped ring edges for terrain falloff and the sandy apron.
// Bound each search to nearby segments instead of scanning the full coast.
export function edgeDistance(paths, radius, closed = false) {
  const lines = []
  for (const path of paths) {
    for (let i = 0; i < path.length - (closed ? 0 : 1); i++) {
      const [x, z] = path[i],
        [u, v] = path[(i + 1) % path.length]
      const dx = u - x,
        dz = v - z,
        s = dx * dx + dz * dz
      if (s > 0) lines.push({ x, z, dx, dz, s })
    }
  }
  const nearby = localIndex(
    lines,
    ({ x, z, dx, dz }) => [
      Math.min(x, x + dx),
      Math.min(z, z + dz),
      Math.max(x, x + dx),
      Math.max(z, z + dz),
    ],
    radius,
    radius * 1.25,
  )
  return (x, z) => {
    let best = radius * radius
    for (const q of nearby(x, z)) {
      const a = x - q.x,
        b = z - q.z
      const t = Math.min(1, Math.max(0, (a * q.dx + b * q.dz) / q.s))
      const d = (a - t * q.dx) ** 2 + (b - t * q.dz) ** 2
      if (d < best) best = d
    }
    return Math.sqrt(best)
  }
}
