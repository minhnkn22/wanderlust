import { placed, roomPoint } from './builder/roomFrame.js'
// A reserved perpendicular space shares the frontage frame with the parked
// cars, curb, planters and door. The lane remains the road graph endpoint.
export const bayDepth = (court) => -court.depth - 2.83
export function parkingSpace(v) {
  if (v?.terrace) {
    const [x, z, angle] = v.parking
    return { x, z, angle }
  }
  if (v?.court?.guestBay == null) return null
  return {
    ...placed(v, bayDepth(v.court), v.court.guestBay),
    angle: v.yaw - Math.PI / 2,
  }
}
export function parkedIn(v, p) {
  const q = parkingSpace(v)
  return (
    q &&
    Math.hypot(p.x - q.x, p.z - q.z) < 1.35 &&
    Math.cos(q.angle - p.angle) > 0.94
  )
}
export function parkingPath(v, p, reverse = false) {
  const slot = parkingSpace(v)
  if (!slot) return null
  if (v.terrace) return parallelPath(v, p, slot, reverse)
  const approach = placed(v, bayDepth(v.court) - 6.25, 0)
  const a = reverse ? { ...approach, angle: v.yaw } : p
  const b = reverse ? p : slot
  const [depth, lateral] = roomPoint(v, a.x, a.z)
  const gap = bayDepth(v.court) - depth
  const turn = Math.abs(lateral - v.court.guestBay)
  if (
    gap < 3.4 ||
    gap > 10 ||
    turn < 2.2 ||
    turn > 11 ||
    Math.cos(a.angle - v.yaw) * Math.sign(lateral - v.court.guestBay) < 0.76
  )
    return null
  const h = (o, r) => ({
    x: o.x - r * Math.sin(o.angle),
    z: o.z - r * Math.cos(o.angle),
  })
  const c = h(a, turn * 0.565),
    d = h(b, -gap * 0.565)
  let path = []
  for (let i = 0; i <= 64; i++) {
    const t = i / 64,
      u = 1 - t
    const point = (k) =>
      u ** 3 * a[k] +
      3 * u * u * t * c[k] +
      3 * u * t * t * d[k] +
      t ** 3 * b[k]
    const tangent = (k) =>
      u * u * (a[k] - c[k]) + 2 * u * t * (c[k] - d[k]) + t * t * (d[k] - b[k])
    path.push({
      x: point('x'),
      z: point('z'),
      angle: Math.atan2(tangent('x'), tangent('z')),
    })
  }
  if (reverse) path.reverse()
  return pathMotion(path, reverse)
}
function pathMotion(path, reverse) {
  let distance = 0
  path.forEach((q, i) => {
    if (i) distance += Math.hypot(q.x - path[i - 1].x, q.z - path[i - 1].z)
    q.d = distance
  })
  return {
    path,
    d: 0,
    reverse,
    wait: 0,
    status: reverse ? 'leaving' : 'parking',
    indicator: reverse ? -1 : 1,
  }
}
// Pull past a parallel space, stop and reverse along two tangent circular
// arcs. Invert the same arcs for a forward departure. The caller checks
// the whole swept path against the parked cars before taking control.
function parallelPath(v, p, slot, leaving) {
  const end = leaving ? p : slot
  const lane = leaving ? v.x - v.terrace.axis + 1.45 : p.x
  const gap = end.x - lane
  if (gap < 1.9 || gap > 4.65 || Math.cos(p.angle) < 0.982) return null
  const radius = 6.1,
    theta = Math.acos(1 - gap / (2 * radius))
  const start = end.z - 2 * radius * Math.sin(theta)
  const advance = p.z - start
  if (!leaving && (advance < 0.08 || advance > 10)) return null
  const path = []
  for (let i = 0; i <= 64; i++) {
    const first = i <= 32,
      angle = (theta * (first ? i : 64 - i)) / 32
    const dx = radius * (1 - Math.cos(angle)),
      dz = radius * Math.sin(angle)
    path.push({
      x: first ? lane + dx : end.x - dx,
      z: first ? start + dz : end.z - dz,
      angle,
    })
  }
  if (leaving) path.reverse()
  const motion = pathMotion(path, leaving)
  motion.parallel = true
  if (!leaving) {
    motion.approach = pathMotion(
      Array.from({ length: 17 }, (_, i) => ({
        x: lane,
        z: p.z - (advance * i) / 16,
        angle: p.angle * (1 - i / 16),
      })),
      false,
    )
  }
  return motion
}
export function stepParking(t, p, dt, free) {
  if (t.approach) {
    const state = stepParking(t.approach, p, dt, free)
    if (state !== 'done') return state
    t.approach = null
    t.pause = 0.52
    return 'moving'
  }
  if (t.pause > 0) {
    t.pause -= dt
    return 'waiting'
  }
  const backing = t.parallel ? !t.reverse : t.reverse
  const left = t.path.at(-1).d - t.d
  const speed = Math.min(
    Math.abs(p.speed) + dt * 1.65,
    backing ? 1.83 : 2.6,
    Math.sqrt(3.5 * left),
  )
  const distance =
    left - speed * dt < 0.001 ? t.path.at(-1).d : t.d + speed * dt
  const i = Math.max(
    1,
    t.path.findIndex((q) => q.d >= distance - 1e-7),
  )
  const a = t.path[i - 1],
    b = t.path[i],
    u = (distance - a.d) / (b.d - a.d)
  const q = {
    x: a.x + (b.x - a.x) * u,
    z: a.z + (b.z - a.z) * u,
    angle:
      a.angle +
      Math.atan2(Math.sin(b.angle - a.angle), Math.cos(b.angle - a.angle)) * u,
  }
  if (!free(q)) {
    p.speed = 0
    t.wait += dt
    return t.wait > 3 ? 'blocked' : 'waiting'
  }
  t.wait = 0
  t.d = distance
  Object.assign(p, q, { speed: backing ? -speed : speed })
  if (distance >= t.path.at(-1).d - 0.001) {
    p.speed = 0
    return 'done'
  }
  return 'moving'
}
