// A draw-independent query on the final indexed-by-cell pavement triangles.
// Retain the existing Float32 buffers. Never raycast the scene (cars, props,
// roofs, etc.) or approximate a street cross-section from its terrain sample.
export function streetContact(grade, lots, layers) {
  const cell = (n) => Math.floor(n / 12)
  const bins = new Map()
  for (const [layer, p] of layers.entries()) {
    for (let i = 0; i < p.length; i += 9) {
      if (Math.max(p[i + 1], p[i + 4], p[i + 7]) < 0.001) continue
      const l = cell(Math.min(p[i], p[i + 3], p[i + 6])),
        r = cell(Math.max(p[i], p[i + 3], p[i + 6]))
      const a = cell(Math.min(p[i + 2], p[i + 5], p[i + 8])),
        b = cell(Math.max(p[i + 2], p[i + 5], p[i + 8]))
      for (let u = l; u <= r; u++)
        for (let v = a; v <= b; v++) {
          const k = u * 65536 + v
          if (!bins.has(k)) bins.set(k, [])
          bins.get(k).push(layer, i)
        }
    }
  }
  return (x, z) => {
    const base = grade.height(x, z)
    if (base <= 0) return base
    for (const { footprint: f } of lots)
      if (Math.abs(f.x - x) <= f.w && Math.abs(f.z - z) <= f.d) return base
    const candidates = bins.get(cell(x) * 65536 + cell(z))
    if (!candidates) return base
    let top = -Infinity
    for (let j = 0; j < candidates.length; j += 2) {
      const p = layers[candidates[j]],
        i = candidates[j + 1]
      const ax = p[i],
        az = p[i + 2],
        dx = x - ax,
        dz = z - az
      const bx = p[i + 3] - ax,
        bz = p[i + 5] - az,
        cx = p[i + 6] - ax,
        cz = p[i + 8] - az
      const det = bx * cz - bz * cx
      if (Math.abs(det) < 1e-8) continue
      const u = (dx * cz - dz * cx) / det,
        v = (dz * bx - dx * bz) / det
      if (u >= -1e-6 && v >= -1e-6 && u + v <= 1.000001)
        top = Math.max(
          top,
          p[i + 1] * (1 - u - v) + p[i + 4] * u + p[i + 7] * v,
        )
    }
    return Number.isFinite(top) ? Math.max(0, top) : base
  }
}
