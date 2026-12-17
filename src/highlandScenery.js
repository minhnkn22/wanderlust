import { elevation, gable } from './facades.js'
import { archAt } from './viaduct'
import * as T from 'three'
import { ridge } from './highland.js'
import { nearestVista } from './stops.js'
import { nearestPad } from './lodges.js'

// All rows here use the existing highway cross section as a local template.
// The row adapter narrows them as the shoulder tapers in.
export function roadside(m, steel, a, b, s, angle, shrubs, r) {
  const mid = s + 3,
    span = ridge.bridge(mid)
  if (span && archAt(mid)) return // full arch renderer owns both parapets
  for (const side of [-1, 1]) {
    const junction = ridge.entrance(mid, side)
    const bay = ridge.bay(mid, side)
    const guard = ridge.guard(mid, side)
    const strip = (l, h, y, c) =>
      m.quad(a(l * side, y), b(l * side, y), b(h * side, y), a(h * side, y), c)
    if (span && !bay) {
      strip(6.37, 6.91, -0.02, 0xb3aa96)
      strip(0, 6.91, -1.15, 0x877966)
      m.quad(
        a(6.91 * side, 0),
        b(6.91 * side, 0),
        b(6.91 * side, -1.15),
        a(6.91 * side, -1.15),
        0x93836f,
      )
      for (const y of [0.13, 0.83]) {
        strip(6.44, 6.88, y, 0xd3c7b3)
        for (const u of [6.44, 6.88])
          m.quad(
            a(u * side, y),
            a(u * side, y - 0.18),
            b(u * side, y - 0.18),
            b(u * side, y),
            0xb2a792,
          )
      }
      for (let k = 0; k < 4; k++) {
        const p = a(6.66 * side, 0.42),
          q = b(6.66 * side, 0.42)
        m.box(
          ...p.map((v, i) => v + ((q[i] - v) * k) / 4),
          0.29,
          0.68,
          0.39,
          0xbeb399,
          angle,
        )
      }
      if (s % 30 === 0) {
        const [x, y, z] = a(0, 0)
        const h = Math.max(3, y - ridge.terrain(x, z) + 10)
        m.box(
          ...a(5.62 * side, -h * 0.5 - 0.56),
          1.04,
          h,
          1.71,
          0x9e927d,
          angle,
        )
      }
      continue
    }
    if (bay || junction) {
      const width = (t) =>
        bay
          ? 9
          : 6.38 +
            (junction[2] === 'track' ? 6 : 10) *
              Math.max(0, 1 - Math.abs(t - junction[0]) / 14)
      m.quad(
        a(6.36 * side, -0.012),
        b(6.36 * side, -0.012),
        b(width(s + 6) * side, -0.057),
        a(width(s) * side, -0.057),
        junction?.[2] === 'track' ? 0x98826b : 0x666366,
      )
      continue
    }
    if (guard) steel.rail(a, b, angle, s)
    if (ridge.strength(s) > 0.96) {
      for (let k = 0; k < 4; k++) {
        const w = side * (8.54 + r() * 3.9)
        const p = a(w, -0.28),
          q = b(w, -0.28),
          t = r()
        if (r() < 0.48)
          shrubs.at(
            ...p.map((v, i) => v + (q[i] - v) * t),
            0.46 + r() * 1.13,
            0.63 + r() * 0.48,
            r() < 0.76 ? 4 : 5,
          )
      }
    }
  }
  if (span) m.quad(a(-6.9, -1), b(-6.9, -1), b(6.9, -1), a(6.9, -1), 0x796f62)
}

// Footprint rings and roof triangulation stay in the same world coordinates as the DEM.
export function houses(m, start, end, project, sample) {
  for (const [s, x, z, height, poly] of ridge.buildings) {
    if (
      s < start ||
      s >= end ||
      nearestVista(s, 145) ||
      Math.abs(nearestPad(s) - s) < 48
    )
      continue
    const q = project(x, z, s, 400)
    if (q.d < 30) continue
    const base = sample(x, z, q)
    if (base < 2) continue
    const ring = poly.map(([u, v]) => new T.Vector2(u, v))
    const h = Math.min(10, Math.max(3, height)),
      y = base + h,
      style = elevation(x, z, { land: 'wood' })
    for (const tri of T.ShapeUtils.triangulateShape(ring, []))
      m.tri(...tri.map((k) => [ring[k].x, y, ring[k].y]), style.cap)
    gable(
      m,
      ring.map((a) => [a.x, y + 0.11, a.y]),
      style,
    )
    const grade = ring.map((a) => sample(a.x, a.y, project(a.x, a.y, s, 400)))
    const stories = Math.max(1, Math.round(h / 3.26)),
      level = h / stories
    ring.forEach((a, i) => {
      const j = (i + 1) % ring.length,
        b = ring[j],
        L = a.distanceTo(b)
      if (L < 0.05) return
      const angle = Math.atan2(a.y - b.y, b.x - a.x)
      const box = (u, v, w, H, d, c) =>
        m.box(
          a.x + (b.x - a.x) * u,
          v,
          a.y + (b.y - a.y) * u,
          w,
          H,
          d,
          c,
          angle,
        )
      // Dark stone toe and timber bents continue down to the downslope DEM.
      const drop = Math.max(2, base - Math.min(grade[i], grade[j]) + 1.2)
      box(0.5, base - drop * 0.5, L, drop, 0.21, 0x645e55)
      box(0.5, base + h * 0.5, L, h, 0.24, style.wall)
      box(0.5, y, L + 0.35, 0.24, 0.68, style.cap)
      const n = Math.max(1, Math.round(L / style.pitch))
      if (L < 2.1) return
      if (drop > 2.5) {
        for (let k = 0; k < n; k++)
          box(k / n, base - drop * 0.5, 0.22, drop, 0.48, 0x4c4136)
        box(0.5, base - 0.14, L, 0.28, 0.6, 0x3b342d)
      }
      for (let f = 0; f < stories; f++) {
        const v = base + level * (f + 0.5),
          W = (0.68 * L) / n,
          H = Math.min(2.1, level * 0.67)
        box(0.5, v - H * 0.5, L, 0.15, 0.54, style.cap)
        for (let k = 0; k < n; k++) {
          const u = (k + 0.5) / n
          box(u, v, W, H, 0.33, 0x30404a)
          box(u, v, 0.095, H, 0.42, 0x74685a)
        }
      }
    })
  }
}
