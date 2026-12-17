// Local metres, +X east, +Z south. Zero is open water in the baked field.
// Separate byte planes are used to compress the signed row differences.
export function rangeGrid(meta, bytes) {
  const { spacing, side, tiles, vertical } = meta
  const area = side * side
  const count = area * tiles.length
  if (
    meta.version !== 1 ||
    !(Number.isInteger(side) && side > 1 && spacing > 0 && vertical > 0) ||
    bytes.length !== count * 2 ||
    !tiles.length
  )
    throw Error('Invalid range grid')
  const xMin = Math.min(...tiles.map((a) => a[0])),
    zMin = Math.min(...tiles.map((a) => a[1]))
  const width = Math.max(...tiles.map((a) => a[0])) - xMin + 1,
    depth = Math.max(...tiles.map((a) => a[1])) - zMin + 1
  if (width * depth > 1e7) throw Error('Range index out of bounds')
  const addresses = new Int32Array(width * depth).fill(-1)
  for (const [k, [x, z]] of tiles.entries()) {
    const at = (z - zMin) * width + x - xMin
    if (!Number.isInteger(x) || !Number.isInteger(z) || addresses[at] !== -1)
      throw Error('Duplicate or invalid range tile')
    addresses[at] = k * area
  }
  const values = new Int16Array(count)
  let h = 0
  for (let k = 0; k < count; k++) {
    h =
      (k % side ? h : 0) + (((bytes[k] | (bytes[k + count] << 8)) << 16) >> 16)
    if (h < 0 || h * vertical > 9000) throw Error('Corrupt range elevations')
    values[k] = h
  }
  function at(i, j) {
    const x = Math.floor(i / side),
      z = Math.floor(j / side)
    if (x < xMin || x >= xMin + width || z < zMin || z >= zMin + depth)
      return undefined
    const base = addresses[(z - zMin) * width + x - xMin]
    if (base < 0) return undefined
    return values[base + (j - side * z) * side + i - side * x] * vertical || -4
  }
  return { spacing, at }
}

// The horizon is a square of fixed world samples, shared across camera angles.
// Odd edge vertices on the near ring lie on the coarse segment.
export function rangePatch(field, ground, cx, cz, near = false) {
  const step = field.spacing / (near ? 2 : 1)
  const edge = near ? 1152 : 5632
  const size = (2 * edge) / step + 1
  if (!Number.isInteger(size) || cx % field.spacing || cz % field.spacing)
    throw Error('Unaligned range patch')
  if (size * size > 65535) throw Error('Range patch exceeds index budget')
  const points = new Float32Array(size * size * 3)
  const fine = new Float32Array(size * size)
  const indices = []
  const get = (i, j) => field.at(i, j) ?? -4
  const sample = (x, z, vtx) => {
    const X = x / field.spacing,
      Z = z / field.spacing
    if (!near) {
      fine[vtx] = get(X, Z)
      return fine[vtx]
    }
    const i = Math.floor(X),
      j = Math.floor(Z),
      u = X - i,
      v = Z - j
    // Match the outer triangle diagonal exactly through the overlap.
    const large =
      u + v <= 1
        ? (1 - u - v) * get(i, j) + u * get(i + 1, j) + v * get(i, j + 1)
        : (u + v - 1) * get(i + 1, j + 1) +
          (1 - v) * get(i + 1, j) +
          (1 - u) * get(i, j + 1)
    const local = ground(x, z)
    // An orbit or lookout can put the eye closer to the shared edge than
    // the distance-based shader blend expects. Pin the shared edge too.
    const rim = Math.max(Math.abs(x - cx), Math.abs(z - cz))
    fine[vtx] = local == null || rim === edge ? large : local
    return large
  }
  for (let z = 0, v = 0; z < size; z++) {
    for (let x = 0; x < size; x++, v++) {
      const dx = x * step - edge,
        dz = z * step - edge
      const k = 3 * v
      points[k] = dx
      points[k + 1] = sample(cx + dx, cz + dz, v)
      points[k + 2] = dz
      if (!x || !z) continue
      const r = Math.max(Math.abs(dx - step / 2), Math.abs(dz - step / 2))
      if (r < (near ? 256 : 1152)) continue
      const a = v - size - 1,
        b = v - size,
        c = v - 1
      if (
        Math.max(
          points[3 * a + 1],
          points[3 * b + 1],
          points[3 * c + 1],
          points[k + 1],
        ) <= 0 &&
        (!near || Math.max(fine[a], fine[b], fine[c], fine[v]) <= 0)
      )
        continue
      indices.push(a, c, b, c, v, b)
    }
  }
  return { points, fine, indices: new Uint16Array(indices) }
}
