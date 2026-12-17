import { compileCliff } from './cliffRoute.js'
import { localIndex } from './blockGraph.js'
import rimPoints from './builder/bayRim.json' with { type: 'json' }
import { edgeDistance } from './cliffBreak.js'
import { ramp } from './swell.js'
import { attachCap } from './cliffGrade.js'
import { scenicJunctions } from './townNetwork.js'
import pack from './builder/bayRoad.json' with { type: 'json' }
import cap from './builder/bayCap.json' with { type: 'json' }
import houses from './builder/bayHouses.json' with { type: 'json' }
import grove from './builder/bayTrees.json' with { type: 'json' }
import park from './builder/bayPark.json' with { type: 'json' }
import routePlan from './builder/bayStops.json' with { type: 'json' }
import geo from './builder/bayFrame.json' with { type: 'json' }
const tour = {
  ...routePlan,
  stops: routePlan.stops.map((stop) =>
    stop.parkPath == null
      ? stop
      : {
          ...stop,
          via: park.paths[stop.parkPath].slice(0, stop.segments),
          spot: park.paths[stop.parkPath][stop.segments],
        },
  ),
}
const anchor = scenicJunctions.find((n) => n.id === tour.gateway)
export const bay = compileCliff(
  { ...pack, grove, houses, park, seaSide: tour.seaSide },
  anchor,
  null,
  { ...tour, geo },
)
const grade = bay.ground
const rim = edgeDistance([bay.coast], 31)
const sand = edgeDistance(bay.beaches, 24, true)
const samples = localIndex(rimPoints, ([x, z]) => [x, z, x, z], 12, 14)
bay.ground = (x, z) => {
  const [u, v] = pack.points.light
  const weight = Math.max(0, Math.min(1, (96 - Math.hypot(x - u, z - v)) / 58))
  const y = grade(x, z) * (1 - weight) + weight * pack.lightHeight
  // Outside Cannery Row, taper the marine terrace toward its mapped
  // beaches and granite shelves. Preserve the road, trail and lighthouse.
  const t = ramp(685, 445, x)
  if (!t) return y
  const distance = rim(x, z)
  if (distance >= 31) return y
  const r = bay.roadAt(x, z)
  if (r.dist < 12 || r.u <= 0) return y
  const cove = ramp(23, 1, sand(x, z))
  const fall = t * ramp(12, 24, r.dist) * ramp(20 + 11 * cove, 0, distance)
  const lip =
    1.53 + (1 - cove) * (1.32 + 0.58 * Math.sin(0.043 * x + 0.062 * z))
  // At cap vertices the nearest sample dominates. Fade into the
  // estimated grade outside coverage and constrain wet LiDAR returns.
  const shelf = y + (Math.min(y, lip) - y) * fall
  let count = 0,
    sum = 0
  for (const [a, b, h] of samples(x, z)) {
    const d = (a - x) ** 2 + (b - z) ** 2
    if (d >= 144) continue
    const w = (1 - d / 144) / (0.35 + d)
    sum += h * w
    count += w
  }
  if (!count) return shelf
  const measured = Math.max(1.45, Math.min(y + 0.44, sum / count))
  const correction = t * ramp(12, 26, r.dist) * ramp(31, 11, distance)
  const blend = 0.65 * ramp(0, 0.04, count) * (1 - cove * ramp(12, 1, distance))
  return shelf + (measured - shelf) * blend * correction
}
attachCap(bay, cap)
