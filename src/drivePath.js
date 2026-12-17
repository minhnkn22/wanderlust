// Shared station frame for the drive simulation, contact and map-based scenes.
import data from './data/road.json' with { type: 'json' }
import refined from './data/refined.json' with { type: 'json' }
import { align } from './alignment.js'
const clamp = (x, a, b) => Math.min(b, Math.max(a, x))
function smoothstep(x, a, b) {
  const t = clamp((x - a) / (b - a), 0, 1)
  return t * t * (3 - 2 * t)
}

export const { stops } = data
export const points = align(data.points, refined)
export const length = points.at(-1)[3]
function index(s) {
  let lo = 0,
    hi = points.length - 1
  while (hi - lo > 1) {
    const mid = (lo + hi) >> 1
    if (points[mid][3] <= s) lo = mid
    else hi = mid
  }
  return lo
}
export function rawPoint(s) {
  const i = index(s),
    a = points[i],
    b = points[i + 1]
  const t = (s - a[3]) / (b[3] - a[3])
  return [
    a[0] + (b[0] - a[0]) * t,
    a[1] + (b[1] - a[1]) * t,
    a[2] + (b[2] - a[2]) * t,
  ]
}
function rounded(s) {
  const p = rawPoint(s)
  // Round out kinks in the simplified centerline, retaining route offsets.
  const i = index(s)
  if (s - points[i][3] > 28 && points[i + 1][3] - s > 28) return p

  const near = points[i + 1][3] - s < s - points[i][3] ? i + 1 : i
  if (near === 0 || near === points.length - 1) return p
  const k = points[near][3],
    w = Math.min(
      26,
      (k - points[near - 1][3]) * 0.46,
      (points[near + 1][3] - k) * 0.46,
    )
  if (Math.abs(s - k) >= w) return p
  const a = rawPoint(k - w),
    b = rawPoint(k + w),
    f = (s - k + w) / (2 * w)
  for (let j = 0; j < 2; j++)
    p[j] =
      a[j] * (1 - f) ** 2 + 2 * points[near][j] * f * (1 - f) + b[j] * f * f
  return p
}
// A few survey junctions have right-angle jogs only a car length
// apart. Smooth just these locally. Keep route metres and all existing
// stop coordinates. Build the render mesh and traffic on the same path.
const turns = new Map()
for (let j = 1; j < points.length - 1; j++) {
  const a = points[j - 1],
    b = points[j],
    c = points[j + 1]
  const cos =
    ((b[0] - a[0]) * (c[0] - b[0]) + (b[1] - a[1]) * (c[1] - b[1])) /
    (Math.hypot(b[0] - a[0], b[1] - a[1]) *
      Math.hypot(c[0] - b[0], c[1] - b[1]))
  const width = Math.min(26, (b[3] - a[3]) * 0.46, (c[3] - b[3]) * 0.46)
  if (cos > 0.86 || width > 20) continue
  // Box-filter the polyline over a 44 m window at the kink.
  for (let k = Math.floor(b[3]) - 53; k <= Math.ceil(b[3]) + 53; k++) {
    const f = 1 - smoothstep(Math.abs(k - b[3]), 18, 52)
    if (!f || (turns.get(k)?.[3] ?? 0) >= f) continue
    const q = rounded(k)
    let x = 0,
      z = 0
    for (let n = -22; n <= 22; n++) {
      const r = rawPoint(k + n)
      x += r[0]
      z += r[1]
    }
    turns.set(k, [
      q[0] + (x / 45 - q[0]) * f,
      q[1] + (z / 45 - q[1]) * f,
      q[2],
      f,
    ])
  }
}
function point(s) {
  const i = Math.floor(s),
    a = turns.get(i),
    b = turns.get(i + 1)
  if (!a && !b) return rounded(s)
  const u = a || rounded(i),
    v = b || rounded(i + 1),
    t = s - i
  return [
    u[0] + (v[0] - u[0]) * t,
    u[1] + (v[1] - u[1]) * t,
    u[2] + (v[2] - u[2]) * t,
  ]
}
export function along(s) {
  const [x, z, coast] = point(s),
    a = point(s - 6),
    b = point(s + 6)
  const angle = Math.atan2(a[0] - b[0], a[1] - b[1])
  return { x, z, angle, coast, s }
}
export function project(x, z, s, range = 110) {
  let best = Infinity,
    result
  const end = index(s + range)
  for (let i = index(s - range); i <= end; i++) {
    const a = points[i],
      b = points[i + 1],
      u = b[0] - a[0],
      v = b[1] - a[1],
      l = b[3] - a[3]
    const t = clamp(((x - a[0]) * u + (z - a[1]) * v) / (u * u + v * v), 0, 1)
    const dx = x - a[0] - u * t,
      dz = z - a[1] - v * t,
      d = dx * dx + dz * dz
    if (d < best) {
      best = d
      result = {
        s: a[3] + t * l,
        d: Math.sqrt(d),
        side: Math.sign(dz * u - dx * v),
        coast: a[2] + t * (b[2] - a[2]),
      }
    }
  }
  // The nearest raw segment can jump across the inside of a turn.
  // Refine against the rounded centreline for nearby road positions.
  if (
    best < 225 &&
    (turns.has(Math.round(result.s)) ||
      Math.abs(points[index(result.s)][3] - result.s) < 32 ||
      Math.abs(points[index(result.s) + 1][3] - result.s) < 32)
  ) {
    let at = result.s
    for (let i = 0; i < 4; i++) {
      const a = point(at - 1),
        b = point(at + 1),
        dx = (b[0] - a[0]) * 0.5,
        dz = (b[1] - a[1]) * 0.5
      const shift =
        ((x - (a[0] + b[0]) * 0.5) * dx + (z - (a[1] + b[1]) * 0.5) * dz) /
        Math.max(0.23, dx * dx + dz * dz)
      at = clamp(at + clamp(shift, -6, 6), 0, length)
      if (Math.abs(shift) < 0.001) break
    }
    const a = along(at)
    result.s = at
    result.d = Math.hypot(x - a.x, z - a.z)
    result.side = Math.sign(
      (x - a.x) * Math.cos(a.angle) - (z - a.z) * Math.sin(a.angle),
    )
  }
  return result
}
