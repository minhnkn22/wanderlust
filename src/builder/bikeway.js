// Lay out painted curb runs in the same metre frame as the imported roads.
// An author supplies two control points per uninterrupted block, omitting
// junctions, stops and driveways. Snap to *one* segment, including its width.
// Reversed source ways never reverse the cyclist's direction.
export function cycleRuns(spec, roads) {
  if (!spec) return []
  const { width, side, blocks } = spec
  if (!(
    width >= 1.3 &&
    width <= 2.5 &&
    Math.abs(side) === 1 &&
    Array.isArray(blocks)
  ))
    throw Error('Invalid bikeway dimensions')
  return blocks.map(([ax, az, bx, bz]) => {
    const len = Math.hypot(bx - ax, bz - az)
    if (!(len >= 7 && len <= 300)) throw Error('Invalid cycle block')
    let best
    for (const [w, p, , level] of roads) {
      if (w < 10 || level) continue
      for (let j = 2; j < p.length; j += 2) {
        const x = p[j - 2],
          z = p[j - 1],
          dx = p[j] - x,
          dz = p[j + 1] - z
        const L = Math.hypot(dx, dz)
        if (L < len - 1) continue
        const along = (a, b) => ((a - x) * dx + (b - z) * dz) / L
        const offset = (a, b) => Math.abs((a - x) * dz - (b - z) * dx) / L
        const start = along(ax, az),
          end = along(bx, bz)
        if (Math.min(start, end) < 0 || Math.max(start, end) > L) continue
        const score = Math.max(offset(ax, az), offset(bx, bz))
        if (score > 2 || score >= (best?.score ?? Infinity)) continue
        const sign = Math.sign(end - start),
          fx = (sign * dx) / L,
          fz = (sign * dz) / L
        const inner = w * 0.5 - 0.26
        const at = (s, out, h) => [
          x + (dx * start) / L + s * fx - side * fz * (inner + out),
          h,
          z + (dz * start) / L + s * fz + side * fx * (inner + out),
        ]
        best = {
          score,
          at,
          length: Math.abs(end - start),
          width,
          angle: Math.atan2(fx, fz),
        }
      }
    }
    if (!best)
      throw Error('No at-grade street under cycle block near ' + [ax, az])
    return best
  })
}
