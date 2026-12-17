import { BufferAttribute, BufferGeometry, Color } from 'three'
import { castArch } from './bridgeForm.js'

// Sample precisely the same six-metre strips as the pavement. Interpolating
// inside each strip keeps the rail base flush even through the curved entries.
function frame(q, along, ridge) {
  const rows = new Map()
  const origin = along(q.center)
  const row = (s) => {
    if (!rows.has(s)) {
      const a = along(s)
      rows.set(s, [
        a.x - origin.x,
        ridge.height(s),
        a.z - origin.z,
        Math.cos(a.angle),
        -Math.sin(a.angle),
      ])
    }
    return rows.get(s)
  }
  const point = ([t, x, h]) => {
    const s = q.center + t,
      k = 6 * Math.floor(s / 6)
    const a = row(k),
      b = row(k + 6),
      u = (s - k) / 6,
      v = 1 - u
    return [
      (a[0] + x * a[3]) * v + (b[0] + x * b[3]) * u,
      a[1] * v + b[1] * u + h,
      (a[2] + x * a[4]) * v + (b[2] + x * b[4]) * u,
    ]
  }
  const depth = (t, w) => {
    const [x, h, z] = point([t, w, 0])
    return Math.max(0, h - ridge.terrain(x + origin.x, z + origin.z))
  }
  return { point, depth, origin }
}

// Face-local UVs in metres. Vertices share an index within each face,
// preserving sharp corners without allocating six copies per quad.
export function bridgeGeometry(q, along, ridge, detailed) {
  const { point, depth, origin } = frame(q, along, ridge)
  const colors = new Map()
  let size = detailed ? 16384 : 4096,
    count = 0
  let xyz = new Float32Array(size * 12),
    uv = new Float32Array(size * 8),
    rgb = new Uint8Array(size * 12)
  function grow(data) {
    const out = new data.constructor(data.length * 2)
    out.set(data)
    return out
  }
  castArch(
    q,
    depth,
    (a, b, c, d, color) => {
      if (count === size) {
        xyz = grow(xyz)
        uv = grow(uv)
        rgb = grow(rgb)
        size *= 2
      }
      let tint = colors.get(color)
      if (!tint) {
        tint = new Color(color).toArray().map((c) => Math.round(c * 255))
        colors.set(color, tint)
      }
      const x = Math.abs(c[0] - a[0]) + Math.abs(d[0] - b[0])
      const w = Math.abs(c[1] - a[1]) + Math.abs(d[1] - b[1])
      const h = Math.abs(c[2] - a[2]) + Math.abs(d[2] - b[2])
      const flat = h < Math.min(x, w)
      const u = flat || x >= w ? 0 : 1,
        v = flat ? 1 : 2
      let i = count * 4
      for (const p of [a, b, c, d]) {
        xyz.set(point(p), i * 3)
        rgb.set(tint, i * 3)
        uv[i * 2] = p[u]
        uv[i * 2 + 1] = p[v]
        i++
      }
      count++
    },
    detailed,
  )
  const index =
    count * 4 > 65535 ? new Uint32Array(6 * count) : new Uint16Array(6 * count)
  for (let i = 0; i < count; i++) {
    const k = i * 4
    index.set([k, k + 1, k + 2, k, k + 2, k + 3], i * 6)
  }
  const geometry = new BufferGeometry()
  geometry.setIndex(new BufferAttribute(index, 1))
  geometry.setAttribute(
    'position',
    new BufferAttribute(xyz.subarray(0, count * 12), 3),
  )
  geometry.setAttribute(
    'color',
    new BufferAttribute(rgb.subarray(0, count * 12), 3, true),
  )
  geometry.setAttribute('uv', new BufferAttribute(uv.subarray(0, count * 8), 2))
  geometry.computeVertexNormals()
  return { geometry, origin }
}
