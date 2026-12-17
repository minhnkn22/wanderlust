// Pack v1 uses the same metre frame as the regional mesh. Each patch includes
// its last row and column. A 40 m feather lets neighbouring surveys disagree
// slightly without leaving a vertical edge. No renderer or network is needed.
import { unpack } from './unpack.js'
const width = 160,
  n = 64,
  step = width / n
const smooth = (t) => (t >= 1 ? 1 : t <= 0 ? 0 : t * t * (3 - 2 * t))
export function reliefGrid(pack, corridor) {
  if (pack.version !== 1 || pack.corridor !== corridor)
    throw Error('Unknown local survey')
  const tiles = new Map(),
    dense = new Set(),
    columns = new Set(),
    ids = new Set()
  let minX = Infinity,
    maxX = -Infinity,
    minZ = Infinity,
    maxZ = -Infinity
  const key = (i, j) => i + ':' + j
  for (const {
    id,
    origin: [ox, oz],
    cells: [cols, rows],
    detail: [l, t, r, b],
    heights,
    tone,
  } of pack.sites) {
    if (
      !id ||
      ids.has(id) ||
      ![ox / width, oz / width, cols, rows, l, t, r, b].every(
        Number.isInteger,
      ) ||
      !(0 <= l && l < r && r <= cols && 0 <= t && t < b && b <= rows)
    )
      throw Error('Invalid local survey ' + id)
    ids.add(id)
    minX = Math.min(minX, ox)
    maxX = Math.max(maxX, ox + cols * width)
    minZ = Math.min(minZ, oz)
    maxZ = Math.max(maxZ, oz + rows * width)
    const w = cols * n + 1,
      h = rows * n + 1
    const bytes = unpack(heights),
      colors = unpack(tone)
    if (bytes.length !== 2 * w * h || colors.length !== w * h)
      throw Error('Bad survey payload ' + id)
    const pixels = new Int16Array(bytes.buffer, bytes.byteOffset, w * h)
    for (let k = 1; k < pixels.length; k++)
      if (k % w) pixels[k] += pixels[k - 1]
    const surface = {
      id,
      w,
      h,
      ox,
      oz,
      pixels,
      colors,
      west: ox + width * l,
      east: ox + width * r,
      north: oz + width * t,
      south: oz + width * b,
    }
    for (let i = 0; i < cols; i++)
      for (let j = 0; j < rows; j++) {
        const k = key(ox / width + i, oz / width + j)
        if (tiles.has(k)) throw Error('Overlapping local survey ' + id)
        columns.add(ox / width + i)
        tiles.set(k, surface)
        if (i >= l && i < r && j >= t && j < b) dense.add(k)
      }
  }
  function site(x, z) {
    if (x < minX || x >= maxX || z < minZ || z >= maxZ) return
    // The windows can be hundreds of kilometres apart. Skip string keys
    // for the many intervening columns with no local data.
    const col = Math.floor(x / width)
    if (columns.has(col)) return tiles.get(key(col, Math.floor(z / width)))
  }
  const weight = (p, u, v) =>
    smooth(Math.min(u, v, p.w - 1 - u, p.h - 1 - v) / 16)
  function height(x, z, base) {
    const p = site(x, z)
    if (!p) return base
    const u = (x - p.ox) / step,
      v = (z - p.oz) / step
    const i = Math.floor(u),
      j = Math.floor(v)
    const k = i + j * p.w
    const row = (a) => p.pixels[a] + (u - i) * (p.pixels[a + 1] - p.pixels[a])
    const y = row(k)
    const scan = (y + (v - j) * (row(k + p.w) - y)) / 8
    return base + (scan - base) * weight(p, u, v)
  }
  function blend(x, z) {
    const p = site(x, z)
    return p ? weight(p, (x - p.ox) / step, (z - p.oz) / step) : 0
  }
  // The shoulder can narrow only on the refined mesh. Fade back to its
  // full width before reaching a 10 m triangle at the outer boundary.
  function interior(x, z) {
    const p = site(x, z)
    return p
      ? smooth(Math.min(x - p.west, p.east - x, z - p.north, p.south - z) / 24)
      : 0
  }
  // Texture cues are sampled only at mesh vertices. Negative channel zero
  // marks local lithology instead of land-use weights, in the same buffer.
  function material(out, x, z) {
    const p = site(x, z)
    if (!p) return false
    const u = (x - p.ox) / step,
      v = (z - p.oz) / step
    const w = weight(p, u, v)
    if (!w) return false
    const pixel = p.colors[Math.round(u) + p.w * Math.round(v)]
    out.push(-w, (pixel >> 3) / 31, (pixel % 8) / 7, 0)
    return true
  }
  const detailed = (i, j) => dense.has(key(i, j))
  function stitch(xyz, i, j, adjacentSteps = 32) {
    // A high-resolution tile and a regular neighbour share their boundary.
    // Tie all intermediate vertices to the adjacent 5 m or 10 m edges.
    const ratio = n / adjacentSteps
    if (![2, 4].includes(ratio)) throw Error('Unknown survey edge interval')
    const edge = (start, stride) => {
      for (let k = 1; k < n; k++) {
        const m = k % ratio
        if (!m) continue
        const h = 3 * (start + k * stride) + 1
        const a = xyz[h - 3 * stride * m]
        const b = xyz[h + 3 * stride * (ratio - m)]
        xyz[h] = a + ((b - a) * m) / ratio
      }
    }
    if (!detailed(i - 1, j)) edge(0, 1)
    if (!detailed(i + 1, j)) edge(n * (n + 1), 1)
    if (!detailed(i, j - 1)) edge(0, n + 1)
    if (!detailed(i, j + 1)) edge(n, n + 1)
  }
  return { height, blend, interior, material, detailed, stitch }
}
