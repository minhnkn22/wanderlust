import { align } from '../src/alignment.js'
import { highwayProjection, registrationAt } from '../src/routePosition.js'
import plan from '../src/data/road.json' with { type: 'json' }
import config from '../src/builder/bigSur.json' with { type: 'json' }
import refined from '../src/data/refined.json' with { type: 'json' }
import registration from '../src/data/registration.json' with { type: 'json' }

// Include *every* change in either road tangent or registration slope.
// Both the moving aerial crop and the player share the same projection.
export function projectRoute(source, tie, adjustments, offsets = []) {
  const points = align(source, adjustments)
  const locate = highwayProjection(points, tie, offsets)
  const samples = [
    ...new Set([...points.map((p) => p[3]), ...offsets.map((o) => o[0])]),
  ].sort((a, b) => a - b)
  let i = 1
  return samples.map((s) => {
    while (points[i][3] < s) i++
    const a = points[i - 1],
      b = points[i],
      t = (s - a[3]) / (b[3] - a[3])
    const x = a[0] + (b[0] - a[0]) * t,
      z = a[1] + (b[1] - a[1]) * t
    const [dx, dz] = registrationAt(offsets, s),
      { lat, lon } = locate({ x, z, s })
    return [x + dx, z + dz, s, lat, lon]
  })
}
export const registeredRoute = () =>
  projectRoute(plan.points, config.tie, refined, registration.offsets)
