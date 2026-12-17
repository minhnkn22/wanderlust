import * as T from 'three'
import { relief } from './headlands'
import { coverage, rise } from './survey'
import { nighttime } from './environment'

// A bearing/elevation profile in the sky, outside the playable street mesh.
// Read near USGS samples first, then the coarser Terrarium elevation grid.
// Each band keeps the highest visible slope along the ray, preserving valleys.
export function horizon(group, plan) {
  if (plan.horizon !== 'coast-dem') return
  const { tile, origin, rotation } = plan.geo
  const lon = ((tile[0] + origin[0] / 4096) / 16384) * 360 - 180
  const lat =
    (Math.atan(Math.sinh(Math.PI * (1 - (tile[1] + origin[1] / 4096) / 8192))) *
      180) /
    Math.PI
  const x = (lon + 118.497) * 90600,
    z = (34.011 - lat) * 111100
  const a = (rotation * Math.PI) / 180
  const sample = (x, z) => {
    const k = coverage(x, z)
    const broad = relief(x, z, 200, 0)
    return k > 0 ? T.MathUtils.lerp(broad, rise(x, z, plan.station), k) : broad
  }
  const y = sample(x, z) + 2
  const mesh = new T.BufferGeometry(),
    points = [],
    colors = [],
    indices = []
  for (const [layer, min, max] of [
    [0, 1000, 2200],
    [1, 605, 1000],
    [2, 285, 605],
  ]) {
    const r = 752 - layer * 27
    for (let j = 0; j <= 720; j++) {
      const theta = (Math.PI * j) / 360
      const dx = Math.sin(theta - a),
        dz = -Math.cos(theta - a)
      let peak = 0
      for (let d = min; d < max; d += layer === 2 ? 7 : 21)
        peak = Math.max(peak, (sample(x + dx * d, z + dz * d) - y) / d)
      const px = r * Math.sin(theta),
        pz = -r * Math.cos(theta),
        base = points.length / 3
      const top = r * peak
      for (let k = 0; k <= 6; k++) {
        const f = k / 6
        const detail =
          Math.cos(theta * 27 + layer * 2 + f * 4) +
          0.49 * Math.sin(84 * theta - 5 * f)
        points.push(px, -6 + f * (6 + top), pz)
        const tint = 0.89 + 0.11 * f + 0.043 * detail
        colors.push(
          (0.255 - 0.064 * layer) * tint,
          (0.32 - 0.071 * layer) * tint,
          (0.412 - 0.105 * layer) * tint,
        )
        if (j && k)
          indices.push(
            base + k - 8,
            base + k - 1,
            base + k,
            base + k - 8,
            base + k,
            base + k - 7,
          )
      }
    }
  }
  mesh.setIndex(indices)
  mesh.setAttribute('position', new T.Float32BufferAttribute(points, 3))
  mesh.setAttribute('color', new T.Float32BufferAttribute(colors, 3))
  const mat = new T.MeshBasicMaterial({
    vertexColors: true,
    side: T.DoubleSide,
    fog: false,
  })
  const ridge = new T.Mesh(mesh, mat)
  ridge.renderOrder = -9
  ridge.name = 'Elevation profile'
  group.add(ridge)
  return (p) => {
    ridge.position.set(p.x, 0, p.z)
    mat.color.setRGB(
      1 - 0.95 * nighttime.value,
      1 - 0.92 * nighttime.value,
      1 - 0.87 * nighttime.value,
    )
  }
}
