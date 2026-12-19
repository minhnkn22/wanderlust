// Tile data drives rendering and contact. The diagonal runs between the +Z
// and +X corners. Sampling bilinearly would sag or float above this mesh.
import { triangle } from './swell.js'

// Look ahead in XZ, including walking across the road. On a diagonal
// either row can enter first, followed by the shared corner.
export function terrainFringe(x, z, previous) {
  if (!previous) return []
  const dx = x - previous.x,
    dz = z - previous.z
  const distance = Math.hypot(dx, dz)
  if (!distance) return
  if (distance > 80) return []
  const i = Math.floor(x / 160),
    j = Math.floor(z / 160)
  const u = Math.floor((x + (64 * dx) / distance) / 160)
  const v = Math.floor((z + (64 * dz) / distance) / 160)
  const cells = []
  const a = i + 4 * (u - i),
    b = j + 4 * (v - j)
  if (u !== i) for (let k = j - 3; k <= j + 3; k++) cells.push([a, k])
  if (v !== j) for (let k = i - 3; k <= i + 3; k++) cells.push([k, b])
  if (u !== i && v !== j) cells.push([a, b])
  return cells
}

// project() searches a station window. On a winding road another arm
// could enter or leave that window between preparation and activation.
// Reject reuse if a changed segment could beat the shared reference point
// anywhere in the cell (including offsets of secondary roots).
export function sameTerrainWindow(i, j, from, to, points, reference) {
  if (from === to) return true
  const lo = Math.min(from, to),
    hi = Math.max(from, to)
  if (hi - lo >= 2200) return false
  const x = 160 * i + 80,
    z = 160 * j + 80
  const reach = Math.hypot(reference[0] - x, reference[1] - z) + 2 * 120
  for (let k = 1; k < points.length; k++) {
    const a = points[k - 1],
      b = points[k]
    if (a[3] > hi + 2200) break
    if (b[3] < lo - 2200 || (a[3] > hi - 2200 && b[3] < lo + 2200)) continue
    if (
      Math.max(a[0], b[0]) >= x - reach &&
      Math.min(a[0], b[0]) <= x + reach &&
      Math.max(a[1], b[1]) >= z - reach &&
      Math.min(a[1], b[1]) <= z + reach
    )
      return false
  }
  return true
}
export function sandbanks(sites, along) {
  return sites.flatMap((site) =>
    (site.drifts || []).map(([at, d, length, width, h]) => {
      const a = along(site.start + at),
        c = Math.cos(a.angle),
        s = Math.sin(a.angle)
      return { x: a.x - d * c, z: a.z + d * s, c, s, length, width, h }
    }),
  )
}
export function reliefAt(x, z, banks) {
  let h = 0
  for (const b of banks) {
    const u = x - b.x,
      v = z - b.z
    const long = u * b.s + v * b.c
    const cross =
      u * b.c -
      v * b.s +
      0.54 * Math.sin(long * 0.49) +
      0.28 * Math.sin(long * 0.77)
    const r = (long / b.length) ** 2 + (cross / b.width) ** 2
    if (r >= 1) continue
    h +=
      b.h *
      (1 - r) ** 2 *
      (1 +
        0.043 * Math.sin(2.75 * long + cross) +
        0.024 * Math.sin(1.37 * long + 4.6 * cross))
  }
  return h
}
export function terrainTile(x0, z0, n, xyz, weights, banks) {
  const step = 160 / n,
    line = n + 1
  const near = banks.filter(
    (b) =>
      Math.abs(x0 + 80 - b.x) < 82 + b.length + b.width &&
      Math.abs(z0 + 80 - b.z) < 82 + b.length + b.width,
  )
  const grid = 0.25,
    row = 160 / grid + 1
  const patches = new Map(),
    index = []
  const add = (a, b, c, d) => index.push(a, c, b, b, c, d)
  const vertices = new Map()
  // Refine just the affected cells, preserving the underlying triangle
  // planes at the boundary. The unmodified shore keeps its survey resolution.
  for (let i = 0; i < n; i++)
    for (let j = 0; j < n; j++) {
      const k = i * line + j,
        x = x0 + step * i,
        z = z0 + step * j
      const size = step / grid
      if (
        !near.some(
          (b) =>
            Math.hypot(b.x - x - step * 0.5, b.z - z - step * 0.5) <
            b.length + b.width + step,
        )
      ) {
        add(k, k + line, k + 1, k + line + 1)
        continue
      }
      const ids = new Uint32Array((size + 1) ** 2)
      patches.set(k, ids)
      const interp = (arr, stride, ch, u, v) => {
        const a = k * stride + ch,
          b = a + line * stride
        return triangle(arr[a], arr[b], arr[a + stride], arr[b + stride], u, v)
      }
      for (let l = 0; l <= size; l++)
        for (let m = 0; m <= size; m++) {
          const key = (i * size + l) * row + j * size + m
          let id = vertices.get(key)
          if (id === undefined) {
            const X = x + l * grid,
              Z = z + m * grid,
              u = l / size,
              v = m / size
            const y = interp(xyz, 3, 1, u, v)
            id = xyz.length / 3
            vertices.set(key, id)
            xyz.push(X, y + reliefAt(X, Z, near), Z)
            for (let ch = 0; ch < 2; ch++)
              weights.push(interp(weights, 2, ch, u, v))
          }
          const slot = l * (size + 1) + m
          ids[slot] = id
          if (l && m)
            add(ids[slot - size - 2], ids[slot - 1], ids[slot - size - 1], id)
        }
    }
  const points = new Float32Array(xyz)
  function height(x, z) {
    const u = (x - x0) / step,
      v = (z - z0) / step
    const i = Math.min(n - 1, Math.floor(u)),
      j = Math.min(n - 1, Math.floor(v))
    let a = i * line + j,
      dx = u - i,
      dz = v - j
    const patch = patches.get(a)
    let b = a + line,
      c = a + 1,
      d = b + 1
    if (patch) {
      const size = step / grid,
        l = Math.min(size - 1, Math.floor(dx * size)),
        m = Math.min(size - 1, Math.floor(dz * size))
      const slot = l * (size + 1) + m
      a = patch[slot]
      b = patch[slot + size + 1]
      c = patch[slot + 1]
      d = patch[slot + size + 2]
      dx = dx * size - l
      dz = dz * size - m
    }
    return triangle(
      points[3 * a + 1],
      points[3 * b + 1],
      points[3 * c + 1],
      points[3 * d + 1],
      dx,
      dz,
    )
  }
  // The drawing and contact buffers share positions. Bound compaction
  // relative to the untouched height so idling cannot dig an infinite pit.
  const rest = new Map()
  function press(x, z, yaw, tire, touch) {
    if (!vertices.size) return
    const c = Math.cos(yaw),
      s = Math.sin(yaw)
    const X = Math.round((x - x0) / grid),
      Z = Math.round((z - z0) / grid)
    for (let u = X - 2; u <= X + 2; u++)
      for (let v = Z - 2; v <= Z + 2; v++) {
        if (u < 0 || v < 0 || u >= row || v >= row) continue
        const id = vertices.get(u * row + v)
        if (id === undefined) continue
        const j = 3 * id,
          dx = points[j] - x,
          dz = points[j + 2] - z
        const r =
          ((c * dx - s * dz) / (tire ? 0.29 : 0.232)) ** 2 +
          ((s * dx + c * dz) / (tire ? 0.436 : 0.328)) ** 2
        if (r >= 1) continue
        if (!rest.has(id)) rest.set(id, points[j + 1])
        const y = rest.get(id) - (tire ? 0.032 : 0.014) * (1 - r) ** 2
        if (y >= points[j + 1]) continue
        points[j + 1] = y
        touch(id)
      }
  }
  return { height, points, index, press }
}
// Project horizontal motion onto the grade. Dry sand shortens the stride
// uphill. Downhill braking increases once the slope steepens.
export function slopePace(grade) {
  return (
    1 /
    (Math.sqrt(1 + grade * grade) *
      (1 + 1.62 * Math.max(0, grade) + 0.8 * Math.max(0, -grade - 0.13)))
  )
}
