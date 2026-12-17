// Local metres. +X follows the beachfront, +Z faces the sea. The scene,
// passengers and camera all sample the same arc-length track.
import { localAt, worldAt } from '../boarding.js'
import pack from './fairground.json' with { type: 'json' }
const tau = Math.PI * 2,
  clamp = (t, l = 0, h = 1) => Math.max(l, Math.min(h, t)),
  cycle = (t, L) => ((t % L) + L) % L
const unit = (a) => {
  const n = Math.hypot(...a)
  return a.map((v) => v / n)
}
const minus = (a, b) => a.map((v, i) => v - b[i])
const mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t)
const offset = (a, b, t) => a.map((v, i) => v + b[i] * t)
const cross = ([a, b, c], [x, y, z]) => [
  b * z - c * y,
  c * x - a * z,
  a * y - b * x,
]
const vertical = [0, 1, 0]

function rise(profile, t) {
  const k = profile.findIndex((p) => p[0] > t)
  if (k <= 0) return profile.at(-1)[1]
  const [a, h] = profile[k - 1],
    [b, y] = profile[k]
  const u = (t - a) / (b - a)
  return h + (y - h) * (0.5 - 0.5 * Math.cos(u * Math.PI))
}

// Alternating nested turnarounds give every lane its own support corridor.
// Solve the straight run from the specified total 3D track length.
function track(data) {
  const { lanes, gap, heights } = data
  function generate(half) {
    const path = []
    const add = (x, y, z, limit = Infinity) => {
      const p = [data.x + x, y, data.z + z],
        prev = path.at(-1)
      path.push({
        p,
        d: prev ? prev.d + Math.hypot(...minus(p, prev.p)) : 0,
        limit,
      })
    }
    for (let i = 0; i < lanes.length; i++) {
      const sign = i % 2 ? -1 : 1
      const a = ((lanes.length - 1) * 0.5 - lanes[i]) * gap
      const b = ((lanes.length - 1) * 0.5 - lanes[(i + 1) % lanes.length]) * gap
      const r = Math.abs(a - b) / 2
      for (let j = 0; j < 216; j++) {
        const t = j / 216
        const station =
          (i === 0 && t < 0.31) || (i === lanes.length - 1 && t > 0.76)
        add(
          sign * half * (t * 2 - 1),
          rise(heights[i], t),
          a,
          station ? 2.65 : i === 0 ? 3.45 : Infinity,
        )
      }
      const count = Math.ceil((Math.PI * r) / 0.45)
      for (let j = 0; j < count; j++) {
        const t = (j * Math.PI) / count
        add(
          sign * (half + r * Math.sin(t)),
          heights[i].at(-1)[1],
          (a + b) / 2 + ((a - b) / 2) * Math.cos(t),
          i === 0 ? 5.1 : Math.sqrt(7.1 * r),
        )
      }
    }
    return {
      path,
      length: path.at(-1).d + Math.hypot(...minus(path.at(-1).p, path[0].p)),
    }
  }
  let half = data.length / (2 * lanes.length)
  for (let i = 0; i < 6; i++)
    half += (data.length - generate(half).length) / (2 * lanes.length)
  const { path, length } = generate(half)
  if (half < 32 || Math.abs(length - data.length) > 0.025)
    throw new Error('Track is too short for this layout')
  const station = half * 0.51
  const get = (i) => path[cycle(i, path.length)]
  const step = (i) =>
    get(i).d - (i % path.length === 0 ? get(i - 1).d - length : get(i - 1).d)
  for (let i = 0; i < path.length; i++) {
    const row = get(i)
    row.f = unit(minus(get(i + 1).p, get(i - 1).p))
    row.speed = Math.min(
      row.limit,
      Math.sqrt(18 + 2 * 9.81 * Math.max(0, data.crest - row.p[1])),
    )
  }
  // Propagate lift, crest and approach limits through the whole closed circuit.
  for (let i = 0; i < 2 * path.length; i++) {
    const row = get(i)
    row.speed = Math.min(
      row.speed,
      Math.sqrt(get(i - 1).speed ** 2 + 2 * step(i) * 7.5),
    )
  }
  for (let i = 2 * path.length - 1; i >= 0; i--) {
    const row = get(i)
    row.speed = Math.min(
      row.speed,
      Math.sqrt(get(i + 1).speed ** 2 + 2 * step(i + 1) * 6.8),
    )
  }
  let seconds = 0
  for (let i = 0; i < path.length; i++) {
    const row = get(i),
      r = unit(cross(vertical, row.f))
    const speed = row.speed
    const curve = minus(get(i + 6).f, get(i - 6).f)
    const bank = clamp(
      Math.atan(
        ((r[0] * curve[0] + r[2] * curve[2]) * speed ** 2) / (9.81 * 5.8),
      ),
      -0.48,
      0.48,
    )
    row.r = unit(offset(r, cross(row.f, r), -Math.tan(bank)))
    row.u = cross(row.f, row.r)
    row.time = seconds
    seconds += (2 * step(i + 1)) / (speed + get(i + 1).speed)
  }
  function lookup(key, value, period) {
    const t = cycle(value, period)
    let lo = 0,
      hi = path.length
    while (hi - lo > 1) {
      const k = (lo + hi) >> 1
      if (path[k][key] <= t) lo = k
      else hi = k
    }
    const a = get(lo),
      b = get(hi)
    return [
      a,
      b,
      (t - a[key]) / ((hi === path.length ? period : b[key]) - a[key]),
      hi === path.length,
    ]
  }
  function sample(distance) {
    const [a, b, t] = lookup('d', distance, length)
    const f = unit(mix(a.f, b.f, t)),
      r = unit(cross(mix(a.u, b.u, t), f))
    return {
      p: mix(a.p, b.p, t),
      f,
      r,
      u: cross(f, r),
      speed:
        ((a.speed + (b.speed - a.speed) * t) * seconds) / (data.duration - 4),
    }
  }
  const [a, b, t] = lookup('d', station, length)
  const start = a.time + (b.time - a.time) * t
  // Bring the train to rest at both ends of the trip. The ramp catches up
  // to track time with unit slope and zero acceleration before the lift.
  const moving = data.duration - 4,
    ramp = Math.min(5, moving / 2)
  function departure(time) {
    const x = time / ramp
    return time * x * (3 + x * (x - 3))
  }
  function speedScale(age) {
    const x = clamp((Math.min(age, data.duration - age) - 2) / ramp)
    return x * (6 + x * (4 * x - 9))
  }
  function distance(age) {
    const t0 = clamp(age - 2, 0, moving)
    const elapsed =
      t0 < ramp
        ? departure(t0)
        : t0 > moving - ramp
          ? moving - departure(moving - t0)
          : t0
    const [a, b, t, wrap] = lookup(
      'time',
      start + (elapsed * seconds) / (data.duration - 4),
      seconds,
    )
    return a.d + ((wrap ? length : b.d) - a.d) * t
  }
  return { sample, distance, length, half, station, speedScale }
}

function cable(data) {
  const { x, end, z, radius: r, bays, height, duration } = data
  const span = end - x,
    arc = Math.PI * r,
    length = 2 * (span + arc)
  function heightAt(u) {
    const t = clamp((u - x) / span),
      boundary = Math.min(t, 1 - t) * bays
    const lift = 0.5 - 0.5 * Math.cos(Math.PI * clamp(boundary))
    return (
      4.2 +
      (height - 4.2) * lift -
      1.08 * Math.sin(t * bays * Math.PI) ** 2 * lift
    )
  }
  function sample(d) {
    const q = cycle(d, length),
      dir = q < length / 2 ? 1 : -1
    const v = q % (length / 2),
      a = Math.max(0, (v - span) / r)
    const u = (dir > 0 ? x : end) + dir * (Math.min(v, span) + r * Math.sin(a))
    const f = [dir * Math.cos(a), 0, dir * Math.sin(a)]
    return {
      p: [u, heightAt(u), z - dir * r * Math.cos(a)],
      f,
      r: cross(vertical, f),
      u: vertical,
      speed: length / duration,
    }
  }
  return {
    length,
    span,
    heightAt,
    sample,
    distance: (age) => (age / duration) * length,
  }
}

function validate(frame, level, config) {
  const { coaster: q, cable: c, arcades, rotunda } = config
  const finite = (...v) => v.every(Number.isFinite)
  const positive = (...v) => v.every((n) => Number.isFinite(n) && n > 0)
  const count = (n) => Number.isInteger(n) && n > 0
  if (config.version !== 1 || !finite(frame.x, frame.z, frame.angle, level))
    throw new Error('Invalid fairground version or pose')
  if (
    !q?.id ||
    !c?.id ||
    q.id === c.id ||
    !finite(q.x, q.z, c.x, c.z, c.end, rotunda.x, rotunda.z) ||
    !positive(
      q.length,
      q.duration - 4,
      q.crest,
      q.gap - 4,
      c.duration,
      c.height - 4.2,
      c.end - c.x,
      c.radius - 1,
      rotunda.radius,
    ) ||
    ![q.cars, c.chairs, c.bays].every(count)
  )
    throw new Error('Invalid fairground ride dimensions or IDs')
  const { lanes, heights } = q
  const n = lanes.length
  if (
    n < 2 ||
    n % 2 ||
    lanes[0] !== 0 ||
    new Set(lanes).size !== n ||
    lanes.some((i) => !Number.isInteger(i) || i < 0 || i >= n) ||
    heights.length !== n
  )
    throw new Error('Invalid track lane order')
  for (let i = 0; i < n; i++) {
    const profile = heights[i]
    if (
      profile.length < 2 ||
      profile[0][0] !== 0 ||
      profile.at(-1)[0] !== 1 ||
      profile.at(-1)[1] !== heights[(i + 1) % n][0][1] ||
      profile.some(
        ([t, y], j) =>
          !finite(t, y) ||
          y < 0.6 ||
          y > q.crest ||
          (j && t <= profile[j - 1][0]),
      )
    )
      throw new Error('Invalid or disconnected coaster height profile')
  }
  if (
    !arcades.some((a) => a[5] === config.entrance) ||
    arcades.some(
      ([x, z, w, d, h, label]) => !finite(x, z) || !positive(w, d, h) || !label,
    )
  )
    throw new Error('Invalid arcade or missing entrance')
}

export function fairground(frame, level, config = frame.fairground ?? pack) {
  validate(frame, level, config)
  const { coaster, cable: sky, rotunda, arcades } = config
  const line = track(coaster),
    lift = cable(sky)
  const gateX = coaster.x - line.half + line.station
  const extent = (coaster.lanes.length - 1) * coaster.gap * 0.5 + 2
  const lane = coaster.z + extent - 2
  const rides = []
  const solids = []
  const rect = (x, z, w, d) => solids.push({ x, z, w, d })
  function gate(ride, x, z) {
    const { id, name, duration } = ride
    rides.push({
      id,
      name,
      duration,
      ...worldAt(frame, x, z),
      angle: frame.angle,
    })
  }
  gate(coaster, gateX, lane + 5.3)
  gate(sky, sky.x, sky.z + 5.3)
  rect(coaster.x, coaster.z, 2 * (line.half + extent), 2 * extent)
  rect(gateX - 7, lane + 2.9, 25, 2.2)
  for (const u of [sky.x, sky.end]) rect(u, sky.z, 10.4, 8.2)
  for (let j = 1; j < sky.bays; j++)
    rect(sky.x + (lift.span * j) / sky.bays, sky.z, 0.75, 0.75)
  for (const [x, z, w, d] of arcades) rect(x, z, w, d)
  function blocks(p, r = 0) {
    const [x, z] = localAt(frame, p)
    return (
      Math.hypot(x - rotunda.x, z - rotunda.z) < rotunda.radius + r ||
      solids.some(
        (q) =>
          Math.abs(x - q.x) < q.w / 2 + r && Math.abs(z - q.z) < q.d / 2 + r,
      )
    )
  }
  function rideAt(p, r = 2.4) {
    return rides.find((q) => Math.hypot(p.x - q.x, p.z - q.z) < r)
  }
  const rotate = ([x, y, z]) => [
    x * Math.cos(frame.angle) + z * Math.sin(frame.angle),
    y,
    z * Math.cos(frame.angle) - x * Math.sin(frame.angle),
  ]
  const world = (p) => offset([frame.x, level, frame.z], rotate(p), 1)
  function camera(id, age) {
    const ride = rides.find((q) => q.id === id)
    if (!ride) return
    const seated = id === coaster.id
    const travel = seated ? line : lift
    const q = travel.sample(travel.distance(clamp(age, 0, ride.duration)))
    const p = offset(
      offset(q.p, q.u, seated ? 1.52 : -1.25),
      q.f,
      seated ? 0.71 : 0.12,
    )
    const lead = seated
      ? offset(q.f, q.u, -0.073)
      : unit(offset(offset(q.f, [0, 0, 1], 0.64), q.u, -0.16))
    return {
      eye: world(p),
      target: world(offset(p, lead, 12)),
      up: rotate(q.u),
      speed: seated ? line.speedScale(age) * q.speed : q.speed,
    }
  }
  return {
    frame,
    level,
    config,
    line,
    lift,
    gateX,
    extent,
    lane,
    rides,
    blocks,
    rideAt,
    camera,
  }
}
