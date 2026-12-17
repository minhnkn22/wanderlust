// Link a long walking corridor to a compact visibility graph at one endpoint.
// Preserve the normal local pathfinder at each bend for traffic and parked cars.
export function shoreTrail(spec) {
  if (
    ![spec.marketId, spec.parlorId].every(
      (id) => id && spec.shops.some((q) => q[6]?.id === id),
    ) ||
    spec.marketId === spec.parlorId ||
    !(
      spec.fleet.min < spec.fleet.max &&
      spec.fleet.start < spec.fleet.end &&
      spec.fleet.wind.length
    ) ||
    [spec.fleet.meadow, spec.fleet.quay].some(
      ([x, a, b]) => !(a < b && Number.isFinite(x + a + b)),
    ) ||
    !(spec.turn.duration > 0 && Number.isFinite(spec.turn.duration)) ||
    spec.scenic.some(
      ([x, z, X, Z, cost]) => !(x < X && z < Z && cost > 0 && cost <= 1),
    ) ||
    spec.strolls.some(
      ([from, to, z]) => !(from < to && Number.isFinite(from + to + z)),
    )
  )
    throw Error('Invalid waterfront activity')
  const points = spec.path.map(([x, z]) => ({ x, z }))
  if (points.length < 2 || !points.every((q) => Number.isFinite(q.x + q.z)))
    throw Error('Invalid waterfront corridor')
  function nearest(q) {
    let best = Infinity,
      key = 0
    for (let i = 0; i < points.length; i++) {
      const d = Math.hypot(points[i].x - q.x, points[i].z - q.z)
      if (d < best) {
        best = d
        key = i
      }
    }
    return key
  }
  return (start, end) => {
    const a = nearest(start),
      b = nearest(end)
    if (a === b) return [end]
    const ordered =
      a < b ? points.slice(a, b + 1) : points.slice(b, a + 1).reverse()
    return [
      ...ordered.filter(
        (q) =>
          Math.hypot(q.x - start.x, q.z - start.z) > 1 &&
          Math.hypot(q.x - end.x, q.z - end.z) > 1,
      ),
      end,
    ]
  }
}
export function tableAngle(age, duration) {
  const t = Math.max(0, Math.min(1, (age / duration - 0.1) / 0.8))
  return Math.PI * t * t * (3 - 2 * t)
}

// Common collision and art anchors for the two borders of the fountain court.
export function planterLocations({ fountain: [x, z] }) {
  return [-17, 17].flatMap((offset) =>
    Array.from({ length: 4 }, (_, i) => [x - 36 + i * 14, z + offset]),
  )
}
