// Local east/south metres. Sampling the coast in this frame also keeps
// the sound below the camera when rounding an irregular promontory.
import { ridge } from './highland.js'
import { surfMix, swellAt, safeSurge, ramp } from './swell.js'
import { surfBreak, breakPeriod, waveCount, section } from './cliffBreak.js'
import pack from './builder/cliffLife.json' with { type: 'json' }

export function cliffMix(site, x, z, time, wind = 0, yaw = 0) {
  const a = site.coastAt(x, z)
  const distance = Math.hypot(a.dist, site.ground(x, z) + 0.32)
  const pan =
    ((a.x - x) * Math.cos(yaw) - (a.z - z) * Math.sin(yaw)) /
    Math.max(0.001, distance)
  const surf = surfMix(
    site.anchor.x + a.x,
    site.anchor.z + a.z,
    time,
    wind,
    distance,
  )
  return { distance, seaPan: pan, surf }
}

export function offshore(site, data = pack.sites[site.id]) {
  data ??= { moorings: [], pods: [] }
  const center = (id) => {
    const c = site.points[id]
    if (c?.length !== 2 || !c.every(Number.isFinite))
      throw Error('Missing offshore anchor ' + id)
    return c
  }
  const fix = ([id, dx, dz, angle, scale]) => {
    const [x, z] = center(id)
    if (![dx, dz, angle, scale].every(Number.isFinite) || !(scale > 0))
      throw Error('Bad offshore layout')
    return { x: x + dx, z: z + dz, angle, scale }
  }
  if (pack.version !== 1) throw Error('Unsupported offshore layout')
  return {
    breaks: (site.surf ?? []).map(center),
    moorings: data.moorings.map(fix),
    pods: data.pods
      .map(fix)
      .map(({ scale, ...origin }) => ({ ...origin, phase: scale })),
  }
}

// The water shader limits the wave on road tiles. It samples the global
// coordinate even when a passing boat or animal is attached to a local root.
export function seaY(site, x, z, time, wind = 0) {
  return (
    -0.32 +
    safeSurge(
      -0.32 - ridge.height(site.s),
      swellAt(site.anchor.x + x, site.anchor.z + z, 65, time, wind).height,
    )
  )
}

const axis = 0.17,
  c = Math.cos(axis),
  s = Math.sin(axis)
// Each rider waits one set before catching the next. Blend from an oval
// paddle path into a real moving crest. Do not reset the actor when the
// wave ribbon reaches shore and recycles at the outer edge of the break.
function course(center, time, index) {
  const cycle = (((time / breakPeriod + (index * 2) / waveCount) % 2) + 2) % 2
  const theta = Math.PI * (cycle - 0.5)
  const u = 35 * Math.sin(theta) - (3 + index * 0.3) * Math.cos(theta)
  const k = (index * 2) % waveCount
  const crest = surfBreak(center, time, u, k)
  const weight = ramp(0.08, 0.24, cycle) * ramp(0.91, 0.74, cycle)
  const along = 35 * Math.sin(theta) + (11 + index) * Math.cos(theta)
  const advance = 0.54 + 0.22 * Math.sin(time * 1.3 + index)
  const x = center[0] + c * u + s * along
  const z = center[1] + s * u - c * along
  return {
    x: x + (crest.x + s * advance - x) * weight,
    z: z + (crest.z - c * advance - z) * weight,
    u,
    weight,
    advance,
    cycle,
  }
}

export function surferPose(site, center, time, index, wind = 0) {
  const { x, z, u, cycle, advance, weight } = course(center, time, index)
  const a = course(center, time - 0.41, index),
    b = course(center, time + 0.41, index)
  let y = seaY(site, x, z, time, wind)
  // Other crests lift the board while paddling back offshore.
  for (let j = 0; j < waveCount; j++) {
    const w = surfBreak(center, time, u, j)
    const d = (x - w.x) * s - (z - w.z) * c
    if (d > section[0][0] || d < section.at(-1)[0]) continue
    let i = 1
    while (section[i][0] > d) i++
    const [d0, h0] = section[i - 1],
      [d1, h1] = section[i]
    const face = h0 + (h1 - h0) * ((d - d0) / (d1 - d0))
    y +=
      ramp(0.0, 0.27, face * w.fade) *
      Math.max(0, -0.32 + (w.y + 0.32) * face - y)
  }
  const ride = ramp(0.215, 0.267, cycle) * ramp(0.76, 0.69, cycle)
  return {
    x,
    z,
    y,
    ride,
    angle: Math.atan2(b.x - a.x, b.z - a.z),
    bank:
      0.05 * Math.cos(1.51 * time + index) +
      weight * (0.25 + 0.14 * Math.sin(advance * 9)),
    pitch: 0.035 * Math.cos(1.29 * time + index) + weight * 0.17,
  }
}

export function podPose(origin, i, time) {
  const phase = time * 0.067 + origin.phase + i * 0.114
  const u = 57 * Math.sin(phase),
    v = 16 * Math.cos(phase) + 4 * i
  const ca = Math.cos(origin.angle),
    sa = Math.sin(origin.angle)
  const arc = (time * 0.186 + origin.phase + i * 0.15) % 1
  const tilt = Math.cos((arc * Math.PI) / 0.49)
  return {
    x: origin.x + ca * u + sa * v,
    z: origin.z - sa * u + ca * v,
    angle:
      origin.angle + Math.atan2(57 * Math.cos(phase), -16 * Math.sin(phase)),
    lift: arc < 0.49 ? 1.41 * Math.sin((arc * Math.PI) / 0.49) - 0.71 : -0.71,
    pitch: -0.61 * tilt,
    arc,
  }
}
