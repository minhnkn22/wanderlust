// Optional additions to a road survey. Same east/south frame as the parent
// site. Site content controls group sizes, positions and exposure to swell.
import { cliffMix, offshore, seaY } from './cliffMotion.js'
import { ramp } from './swell.js'
import book from './builder/bayLife.json' with { type: 'json' }

export function inlet(site, recipe = book.sites[site.id]) {
  if (!recipe || book.version !== 1) throw Error('Missing or unsupported inlet')
  const { exposure, perchDepth } = recipe
  if (
    !Number.isFinite(exposure[0] + exposure[1] + perchDepth) ||
    exposure[0] >= exposure[1] ||
    !(perchDepth > 0)
  )
    throw Error('Invalid bay exposure')
  const ids = new Set()
  function position([id, point, dx, dz, angle, size]) {
    const anchor = site.points[point]
    if (
      !id ||
      ids.has(id) ||
      !anchor ||
      ![...anchor, dx, dz, angle, size].every(Number.isFinite) ||
      size <= 0
    )
      throw Error('Invalid bay placement ' + id)
    ids.add(id)
    return { id, x: anchor[0] + dx, z: anchor[1] + dz, angle, size }
  }
  return {
    ...offshore(site, recipe),
    perchDepth,
    walks: recipe.walks,
    rocks: recipe.rocks.map(position),
    trails: recipe.trails.map(position),
  }
}

export function bayAudio(
  site,
  x,
  z,
  time,
  wind = 0,
  yaw = 0,
  recipe = book.sites[site.id],
) {
  const mix = cliffMix(site, x, z, time, wind, yaw)
  const [inner, outer] = recipe.exposure
  const open = ramp(inner, outer, site.roadAt(x, z).d)
  const q = mix.surf
  // A protected inlet has mostly lapping water. Preserve the same wave
  // phase, propagation delay and panning when reaching the outer headland.
  q.crash *= 0.24 + 0.76 * open
  q.fizz *= 0.73 + 0.27 * open
  q.exposure = 0.64 + 0.36 * open
  q.lapping = (1 - open) * ramp(125, 22, mix.distance)
  q.calls = ramp(115, 35, mix.distance)
  return mix
}

export function paddlePose(site, origin, i, t, wind = 0) {
  // Lag the leader along a common oval. The wake and the hands follow the
  // same beat. Each end slows into a turn, with a brief glide between strokes.
  const cadence = 2.18 + i * 0.16
  const phase = t * cadence + origin.size + i * 2.21
  const theta = 0.054 * t + origin.size - i * 0.39 - 0.003 * Math.sin(2 * phase)
  const sin = Math.sin(theta),
    cos = Math.cos(theta)
  const u = 33 * sin,
    v = 13 * cos
  const ca = Math.cos(origin.angle),
    sa = Math.sin(origin.angle)
  const x = origin.x + ca * u + sa * v,
    z = origin.z - sa * u + ca * v
  const angle = origin.angle + Math.atan2(33 * cos, -13 * sin)
  const y = seaY(site, x, z, t, wind)
  const tilt = (axis, length) => {
    const dx = Math.sin(axis) * length,
      dz = Math.cos(axis) * length
    return Math.atan2(
      seaY(site, x + dx, z + dz, t, wind) - seaY(site, x - dx, z - dz, t, wind),
      2 * length,
    )
  }
  return {
    x,
    z,
    y,
    phase,
    angle,
    pitch: -tilt(angle, 1.65),
    bank: tilt(angle + Math.PI / 2, 0.41) - 0.051 * Math.sin(phase),
  }
}
