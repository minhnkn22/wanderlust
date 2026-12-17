import { localIndex } from './blockGraph.js'
import { cliff } from './cliffRoute.js'
import cap from './builder/cliffCap.json' with { type: 'json' }

// Render and sample the exact same triangles for every headland.
export function attachCap(site, mesh) {
  let positions, sample
  site.cap = mesh
  site.capPositions = () => {
    if (!positions) {
      positions = new Float32Array(mesh.points.length * 3)
      let i = 0
      for (const [x, z] of mesh.points) {
        positions[i++] = x
        positions[i++] = site.ground(x, z) - 0.108
        positions[i++] = z
      }
    }
    return positions
  }
  site.terrainHeight = (x, z) => {
    sample ??= capHeight(site.capPositions(), mesh.indices, site.ground)
    return sample(x, z)
  }
  return site
}
attachCap(cliff, cap)
export const capPositions = cliff.capPositions
export const terrainHeight = cliff.terrainHeight
export function terrainFor(site) {
  return site === cliff ? terrainHeight : (site.terrainHeight ?? site.ground)
}
// Query the actual triangulated bluff, including cut slopes where nearest
// road grade can change abruptly. Only a local handful of triangles are tested.
export function capHeight(v, f, ground) {
  const lookup = localIndex(
    Array.from({ length: f.length / 3 }, (_, i) => 3 * i),
    (i) => {
      const a = 3 * f[i],
        b = 3 * f[i + 1],
        c = 3 * f[i + 2]
      return [
        Math.min(v[a], v[b], v[c]),
        Math.min(v[a + 2], v[b + 2], v[c + 2]),
        Math.max(v[a], v[b], v[c]),
        Math.max(v[a + 2], v[b + 2], v[c + 2]),
      ]
    },
    0,
    21,
  )
  return (x, z) => {
    for (const i of lookup(x, z)) {
      const a = 3 * f[i],
        b = 3 * f[i + 1],
        c = 3 * f[i + 2]
      const dx = x - v[a],
        dz = z - v[a + 2]
      const u = v[b] - v[a],
        w = v[b + 2] - v[a + 2],
        s = v[c] - v[a],
        t = v[c + 2] - v[a + 2]
      const det = u * t - w * s
      if (!det) continue
      const A = (dx * t - dz * s) / det,
        B = (dz * u - dx * w) / det
      if (A >= -1e-7 && B >= -1e-7 && A + B < 1.0000001)
        return v[a + 1] * (1 - A - B) + A * v[b + 1] + B * v[c + 1]
    }
    return ground(x, z)
  }
}
