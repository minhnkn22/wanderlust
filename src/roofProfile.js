// Bake a compact, longitudinal collision envelope from the neutral model in
// metres (Y up, -Z forward). Sample once, before placement, streaming or LOD.
// Close the gaps between roof pillars and sparse, flat panels. The walkable
// width is deliberately inset from the mirrors and side glass.
const pitch = 0.1
export function roofProfile(root) {
  root.updateMatrixWorld(true)
  const samples = new Map()
  root.traverseVisible((mesh) => {
    if (!mesh.isMesh) return
    const points = mesh.geometry.attributes.position
    const m = mesh.matrixWorld.elements
    for (let i = 0; i < points.count; i++) {
      const x = points.getX(i),
        y = points.getY(i),
        z = points.getZ(i)
      const height = m[1] * x + m[5] * y + m[9] * z + m[13]
      if (height < 0.48) continue
      const depth = m[2] * x + m[6] * y + m[10] * z + m[14]
      const k = Math.round(depth / pitch)
      if (height > (samples.get(k) ?? 0)) samples.set(k, height)
    }
  })
  if (!samples.size) return null
  const start = Math.min(...samples.keys())
  const end = Math.max(...samples.keys())
  const heights = []
  for (let i = start; i <= end; i++) {
    if (samples.has(i)) heights.push(samples.get(i))
    else {
      let j = i + 1
      while (!samples.has(j)) j++
      const last = heights.at(-1)
      heights.push(last + (samples.get(j) - last) / (j - i + 1))
    }
  }
  const smooth = heights.map(
    (y, i) => (2 * y + (heights[i - 1] ?? y) + (heights[i + 1] ?? y)) / 4,
  )
  return {
    start: start * pitch,
    end: end * pitch,
    heights: smooth,
    peak: Math.max(...smooth),
  }
}

// Returns both a hard lateral boundary and an upper shoe support. Keep
// approaching feet out of the doors while still letting them walk off an edge.
export function roofAt(x, z, car, profile, base = 0, slope = 0) {
  const u = x - car.x,
    v = z - car.z
  if (!profile || Math.abs(u) > 4 || Math.abs(v) > 4) return null
  const c = Math.cos(car.angle),
    s = Math.sin(car.angle)
  const across = Math.abs(u * c - v * s),
    along = u * s + v * c
  const gap = Math.max(
    across - 0.83,
    profile.start - along,
    along - profile.end,
  )
  if (gap > 0.47) return null
  const k = Math.min(
    profile.heights.length - 1,
    Math.max(0, (along - profile.start) / pitch),
  )
  const j = Math.floor(k),
    lo = profile.heights[j],
    hi = profile.heights[j + 1] ?? lo
  const y =
    base + lo + (hi - lo) * (k - j) - 0.043 * across * across - along * slope
  return { gap, y, peak: base + profile.peak }
}
