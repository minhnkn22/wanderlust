import { parkDatum, trailAt, distance } from './reserves.js'
import chapter from './builder/malibu.json' with { type: 'json' }
import core from './routeStops.json' with { type: 'json' }
import { worldAt, localAt } from './boarding.js'
const guide = [
  ...core,
  ...chapter.stops.filter((q) => q.guide).map((q) => ({ ...q, s: q.station })),
].sort((a, b) => a.s - b.s)
export const excursions = guide
export const placesOfInterest = guide.map(({ name, s, id, station }) => ({
  name,
  s,
  id: 'route',
  vista: id,
  outing: station != null ? id : undefined,
  keywords: 'vista scenic overlooks big sur coast discovery',
  x: 3,
  z: 0,
}))
const scans = guide.filter((v) => v.surface)
export const nearestVista = (s, r = 38) =>
  guide.find((v) => Math.abs(s - v.s) < r)
export const scenicGround = (s) => scans.find((v) => Math.abs(v.s - s) < 1200)
const ramp = (u) => {
  u = Math.min(1, Math.max(0, u))
  return u * u * (3 - 2 * u)
}
export function coastElevation(s) {
  const v = scenicGround(s)
  return v
    ? v.surface.base * ramp((900 - Math.abs(s - v.s)) / 450)
    : parkDatum(s)
}
export function surveyGround(x, z, q, h) {
  const v = scenicGround(q.s)
  if (!v) return h
  const { step, radius, elev, base, x: x0, z: z0 } = v.surface
  const u = (x - x0) / step + radius,
    w = (z - z0) / step + radius,
    n = 2 * radius + 1
  if (Math.min(u, w, n - 1 - u, n - 1 - w) <= 0) return h
  const i = Math.floor(u),
    j = Math.floor(w),
    k = i + j * n
  const blend = (a, b, t) => a + (b - a) * t
  const height = blend(
    blend(elev[k], elev[k + 1], u - i),
    blend(elev[k + n], elev[k + n + 1], u - i),
    w - j,
  )
  const distance = Math.abs(q.s - v.s)
  const apron = q.side < 0 ? 19 + 67 * ramp((245 - distance) / 60) : 19
  const land = blend(-0.11, height - base, ramp((q.d - apron) / 32))
  const weight =
    ramp((1000 - distance) / 400) *
    ramp(Math.min(u, w, n - 1 - u, n - 1 - w) / 10)
  return blend(h, land, weight)
}
// Reusable short boardwalk from a bay to an ocean-facing landing.
// The same rectangles drive construction, foot height and navigation.
export function promenade(spot) {
  const b = spot.bluff
  if (!b) return []
  return [
    [-17, -14, 9, b.z + 1.5],
    [b.end + 5, -16, b.z - 1.5, b.z + 1.5],
    [b.end, b.end + 6, b.z - 4, b.z + 4],
  ]
}
export function onWalk(at, r = 0) {
  if (!at?.spot.bluff) return false
  return promenade(at.spot).some(
    ([l, h, a, b]) =>
      at.x >= l + r && at.x <= h - r && at.z >= a + r && at.z <= b - r,
  )
}
export function around(p, along) {
  const spot = nearestVista(p.s, 55)
  if (!spot) return null
  const a = along(spot.s),
    [x, z] = localAt(a, p)
  const b = spot.bluff
  const landing = b && x < b.end + 7
  const bx = landing ? b.end + 2.53 : -15.6,
    bz = landing ? b.z : 4.8
  const at = { spot, x, z }
  return {
    spot,
    a,
    x,
    z,
    bx,
    bz,
    bench: Math.hypot(x - bx, z - bz) < 1.95,
    guide: Math.hypot(x + 14.4, z + 3.4) < 3.3,
    here:
      (spot.trail && distance(p, trailAt(spot.s).points.at(-1)) < 14) ||
      onWalk(at) ||
      (x < -6.55 && Math.abs(z) < 23),
  }
}
export function restSeat(p, along) {
  const at = around(p, along)
  return at?.bench
    ? {
        ...worldAt(at.a, at.bx, at.bz),
        angle: at.a.angle + Math.PI / 2,
        cam: at.a.angle + 1.7,
        vista: at.spot.id,
        sunset: true,
      }
    : null
}
export function vistaBlock(p, r, along) {
  const at = around(p, along)
  if (!at) return false
  if (
    at.spot.bluff &&
    at.z > 8.25 &&
    at.z < at.spot.bluff.z + 6 &&
    at.x < -12.46
  ) {
    if (r > 0.6) return true
    if (Math.abs(at.z - at.bz) < 1.16 + r && Math.abs(at.x - at.bx) < 0.32 + r)
      return true
    const neck = at.x >= -17 + r && at.x <= -14 - r && at.z < 10
    if (neck || onWalk(at, r)) return false
    if (at.x < -17 + r || (at.z > 9.4 && at.x < -13.6)) return true
  }
  if (!at.here) return false
  const { x, z } = at
  return (
    x < -17.48 + r ||
    (r > 0.6 && x < -12.74 + r) ||
    Math.hypot(x + 14.4, z + 3.4) < 0.4 + r ||
    (Math.abs(z - 4.8) < 1.16 + r && Math.abs(x + 15.6) < 0.32 + r) ||
    (Math.abs(z + 7.2) < 1.36 + r && Math.abs(x + 15.95) < 0.22 + r)
  )
}
export function remember(pack, id, kind, trip) {
  const book = (pack.journal ??= {})
  const page = (book[id] ??= { seen: trip.hour, photos: 0 })
  if (kind === 'photo') page.photos++
  if (kind === 'talk') page.talked = true
  if (kind === 'rest') page.rested = true
  return page
}
