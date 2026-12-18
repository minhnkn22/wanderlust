import { gallery, footpath } from './homeFront.js'
import { curbPlans } from './builder/verge.js'
import { curb } from './curb.js'
import { spatialIndex } from './plots'
import * as T from 'three'
import { Batch, rand } from './geometry'
import { blocks, frontage, paintIntervals } from './builder/block'
import { grove } from './chaparral'
import { curbView } from './curbView'
import { paving } from './world'
import grass from './assets/grass_path_3.webp?inline'
import { streetTreeKind } from './builder/trees.js'

const lawn = new T.TextureLoader().load(grass)
lawn.colorSpace = T.SRGBColorSpace
lawn.wrapS = lawn.wrapT = T.RepeatWrapping
lawn.repeat.setScalar(0.18)
lawn.anisotropy = 4
export const turf = new T.MeshLambertMaterial({
  map: lawn,
  vertexColors: true,
  side: T.DoubleSide,
})

// Shared by the closest layer of mapped buildings. Keep framing, roof and
// the front door on the same edge even as cells are streamed out and back.
export function streetFace(plot, roadsAt, closest) {
  let road,
    dist = Infinity
  roadsAt(plot.x, plot.z, 40, (q) => {
    if (q.w < 8) return false
    const p = closest(plot.x, plot.z, [[q.w, q.poly]])
    if (p.d < dist) {
      dist = p.d
      road = p
    }
    return false
  })
  if (dist >= 36 ** 2) return null
  const edge = frontage(plot.poly, road)
  if (!edge) return null
  return {
    ...edge,
    road,
    setback: Math.hypot(edge.x - road.x, edge.z - road.z) - road.name * 0.5,
  }
}
export function porch(plot, m, glass) {
  const { x, z, c, s, w, side } = plot.face,
    h = Math.min(85, plot.height)
  const r = rand(plot.seed),
    angle = Math.atan2(-s, c)
  const point = (u, y, v) => [
    x + u * c + v * s * side,
    y,
    z + u * s - v * c * side,
  ]
  const box = (u, y, v, a, b, d, color) =>
    m.box(...point(u, y, v), a, b, d, color, angle)
  const trim = [0xefe5d1, 0xebe8df, 0xffedce, 0xd5d8ca][Math.floor(r() * 4)]
  const accent = [0x47615f, 0x364357, 0xb16a45, 0x674236, 0x839176][
    Math.floor(r() * 5)
  ]
  const dark = 0x373836,
    low = h <= 7.5 && w < 20
  const levels = Math.min(5, Math.max(1, Math.round(h / 3.55))),
    storey = h / levels
  const count = Math.max(2, Math.min(11, Math.round(w / 3.25))),
    bay = w / count,
    entry = Math.floor(r() * count)
  box(0, 0.21, 0.04, w, 0.43, 0.15, 0x827974)
  box(0, h - 0.1, 0.13, w + 0.2, 0.24, 0.47, trim)
  box(0, h - 0.26, 0.06, w, 0.09, 0.2, 0x63554a)
  // Extend the same Spanish revival eave and gallery language to walk-ups.
  if (levels >= 2 && w > 6 && plot.face.setback > 1.55 && plot.seed % 3) {
    const span = Math.min(3.23, w * 0.39)
    const limit = w * 0.5 - span - 0.14
    const middle = Math.min(
      limit,
      Math.max(-limit, (entry + 0.5) * bay - w * 0.5),
    )
    gallery(m, point, middle - span, middle + span, storey + 0.04, trim, dark)
  }
  if (plot.seed % 2 === 0) {
    box(0, h - 0.42, 0.23, w + 0.18, 0.107, 0.584, 0x84543e)
    const n = Math.min(16, Math.ceil(w / 0.57))
    for (let k = 0; k < n; k++) {
      const x = ((k + 0.5) * w) / n - w * 0.5
      m.quad(
        point(x - 0.068, h - 0.48, 0.04),
        point(x + 0.068, h - 0.48, 0.04),
        point(x + 0.068, h - 0.62, 0.44),
        point(x - 0.068, h - 0.62, 0.44),
        0x6c4832,
      )
    }
  }
  if (low && r() < 0.75) {
    const rise = Math.min(1.7, w * 0.18)
    m.tri(
      point(-w / 2, h, 0.01),
      point(0, h + rise, 0.01),
      point(w / 2, h, 0.01),
      trim,
    )
    for (const k of [-1, 1]) {
      m.quad(
        point(0, h + rise + 0.04, 0.55),
        point(k * (w / 2 + 0.36), h - 0.03, 0.55),
        point(k * (w / 2 + 0.36), h - 0.03, -5),
        point(0, h + rise + 0.04, -5),
        0x815445,
      )
      m.pole(
        point(0, h + rise, 0.55),
        point(k * (w / 2 + 0.37), h - 0.04, 0.55),
        0.105,
        0.105,
        0x694436,
        5,
      )
    }
    for (let i = 0; i < 4; i++)
      box(
        0,
        h + rise * 0.2 + i * 0.1,
        0.043,
        0.7 - i * 0.05,
        0.059,
        0.08,
        accent,
      )
  }
  for (let j = 0; j < levels; j++)
    for (let i = 0; i < count; i++) {
      const u = (i + 0.5) * bay - w / 2,
        y = j * storey
      if (!j && i === entry) {
        footpath(m, point, u, plot.face.setback - 1.36)
        box(u, 1.17, 0.045, 1.32, 2.35, 0.14, trim)
        box(u, 1.12, 0.13, 1.08, 2.24, 0.08, accent)
        for (const k of [-1, 1]) {
          box(u + 0.22 * k, 0.57, 0.18, 0.38, 0.75, 0.045, 0x574939)
          box(u + 0.22 * k, 1.61, 0.18, 0.37, 0.76, 0.045, 0x34444a)
        }
        // Entry fixtures share the same oriented frontage as the porch.
        if (bay > 2.25) {
          for (const k of [-1, 1]) {
            box(u + k * 0.87, 1.86, 0.096, 0.134, 0.304, 0.155, 0x352e2a)
            box(u + k * 0.87, 1.87, 0.179, 0.094, 0.226, 0.037, 0xffdda0)
            box(u + k * 0.87, 2.03, 0.104, 0.21, 0.052, 0.205, 0x433d39)
          }
          box(u, 0.045, 0.394, 1.19, 0.047, 0.51, 0x927255)
          box(u - 0.85, 1.15, 0.118, 0.28, 0.361, 0.19, 0x475359)
          box(u - 0.85, 1.212, 0.22, 0.19, 0.019, 0.016, 0x171a1d)
        }
        box(u + 0.35, 1.05, 0.224, 0.058, 0.19, 0.082, 0xd3ac66)
        box(u, 2.44, 0.31, Math.min(bay, 2.3), 0.16, 0.97, 0x644939)
        box(u, 2.54, 0.32, Math.min(bay, 2.33), 0.07, 1, accent)
        continue
      }
      const a = Math.min(bay * 0.32, 1.18),
        b = y + 0.89,
        t = Math.min(y + storey - 0.42, b + 1.51)
      if (t <= b) continue
      box(u, (t + b) / 2, 0.045, a * 2 + 0.19, t - b + 0.24, 0.134, trim)
      glass.quad(
        point(u - a, b, 0.124),
        point(u - a, t, 0.124),
        point(u + a, t, 0.124),
        point(u + a, b, 0.124),
        0xf3f4f1,
      )
      for (const k of [-1, 0, 1])
        box(u + k * a, (b + t) / 2, 0.14, 0.065, t - b + 0.09, 0.088, dark)
      box(u, b - 0.055, 0.14, 2 * a + 0.34, 0.11, 0.35, trim)
      box(u, t - 0.42, 0.15, 2 * a, 0.051, 0.07, dark)
      if (j < 2 && a > 0.69 && t - b > 0.78) {
        const stripe = rand(plot.seed + 148 * i + 17 * j)
        const extent = Math.round(1 + stripe() * 6)
        if (stripe() < 0.62)
          for (let k = 1; k <= extent; k++)
            m.quad(
              point(u - a, t - 0.11 * k, 0.135),
              point(u + a, t - 0.11 * k, 0.135),
              point(u + a, t - 0.11 * k + 0.078, 0.148),
              point(u - a, t - 0.11 * k + 0.078, 0.148),
              0x968f80,
            )
        if (stripe() < 0.46) {
          box(u, b - 0.18, 0.206, a * 1.67, 0.232, 0.264, 0xae6c4d)
          box(u, b - 0.082, 0.21, a * 1.72, 0.055, 0.285, 0xc58c62)
          for (let k = 0; k < 16; k++) {
            const start = u + (stripe() - 0.5) * a * 1.58
            const end = start + 0.24 * (stripe() - 0.5)
            const top = b + stripe() * 0.27
            m.tri(
              point(start - 0.09, b - 0.08, 0.245),
              point(start + 0.09, b - 0.08, 0.245),
              point(end, top, 0.42),
              k % 2 ? 0x56704b : 0x708256,
            )
            if (k % 2)
              m.tri(
                point(end - 0.065, top - 0.035, 0.427),
                point(end + 0.04, top - 0.062, 0.427),
                point(end, top + 0.045, 0.438),
                k % 3 ? 0xf39887 : 0xffebc1,
              )
          }
        }
      }
      if (low && a > 0.77)
        for (const k of [-1, 1])
          box(
            u + k * (a + 0.2),
            (b + t) / 2,
            0.08,
            0.23,
            t - b + 0.07,
            0.12,
            accent,
          )
    }
}

export function neighborhood(
  group,
  plan,
  data,
  solids,
  wallAt,
  roadsAt,
  closest,
) {
  const cells = new Map(),
    garage = new T.Group()
  group.add(garage)
  const drawCars = curbView(garage)
  const props = spatialIndex(
    solids.map(([x, z]) => ({ x, z, l: x, u: x, top: z, bottom: z })),
  )
  const bays = [],
    config = plan.streetTrees
  const avoid = (p, r) =>
    plan.businesses.some(
      (v) =>
        (Math.abs(p.x - v.footprint.x) < v.footprint.w + r + 3 &&
          Math.abs(p.z - v.footprint.z) < v.footprint.d + r + 3) ||
        (v.parking &&
          Math.hypot(p.x - v.parking[0], p.z - v.parking[1]) < r + 6),
    )
  function clear(p, r) {
    return (
      !avoid(p, r) &&
      !wallAt(
        p.x,
        p.z,
        r,
        (q) =>
          p.x > q.l - r &&
          p.x < q.u + r &&
          p.z > q.top - r &&
          p.z < q.bottom + r,
      ) &&
      !roadsAt(
        p.x,
        p.z,
        r + 10,
        (q) =>
          q.w > 3 && closest(p.x, p.z, [[q.w, q.poly]]).d < (q.w / 2 + r) ** 2,
      )
    )
  }
  const bucket = (p) => {
    const id = Math.floor(p.x / 150) + '/' + Math.floor(p.z / 150)
    if (!cells.has(id)) cells.set(id, [])
    return cells.get(id)
  }
  const paint = new Batch()
  for (const a of paintIntervals(blocks(data.roads, config))) {
    const { length, width, point, seed } = a,
      r = rand(seed)
    for (const row of curbPlans(a, clear)) {
      const edge = point((row.u + row.end) / 2, row.side * width * 0.5)
      if (row.pole) solids.push([row.pole.x, row.pole.z, 0.135, 0.135])
      bucket(edge).push({ a, curb: row })
    }
    for (const [lo, hi] of a.runs) {
      for (const end of [lo, hi]) {
        if (end === 0 || end === length || hi - lo < 14) continue
        const at = end === lo ? lo + 1.75 : hi - 1.75
        const pos = point(at, 0)
        // A controlled crossing paints all four legs from its own frame.
        if (
          plan.avenues?.intersections.some(
            ({ center: [x, z], widths }) =>
              Math.hypot(x - pos.x, z - pos.z) < Math.max(...widths) * 0.5 + 5,
          )
        )
          continue
        bucket(pos).push({ a, at, crossing: true })
      }
      const start = lo + (lo > 0 ? 3.5 : 0),
        stop = hi - (hi < length ? 3.5 : 0)
      const line = (v, w, color) => {
        const at = (u, d) => {
          const p = point(u, d)
          return [p.x, -0.009, p.z]
        }
        paint.quad(
          at(start, v),
          at(start, v + w),
          at(stop, v + w),
          at(stop, v),
          color,
        )
      }
      for (const side of [-1, 1]) {
        if (width >= 9) line(0.17 * side - 0.066, 0.132, 0xd4a246)
        line((width * 0.5 - 0.3) * side - 0.068, 0.136, 0xc4bfb2)
      }
    }
    for (const side of [-1, 1]) {
      const v = side * (width / 2 + 3.25)
      for (let u = 9 + r() * 5; u < length - 8; u += 13.8 + r() * 4) {
        const p = point(u, v)
        if (
          !clear(p, 0.8) ||
          ![u - 5, u + 5].every((k) => clear(point(k, v + side * 1.3), 1.24))
        )
          continue
        const plot = { a, u, v, side, p, salt: Math.floor(r() * 1e9) }
        if (!clear(point(u, v + side * 1.55), 1.1)) continue
        const car = point(u, side * (width / 2 + 1.31))
        if (
          r() < 0.25 &&
          [u - 2.55, u, u + 2.55].every((t) =>
            clear(point(t, side * (width / 2 + 1.31)), 1.03),
          ) &&
          !props(
            car.x,
            car.z,
            3,
            ({ x, z }) => Math.abs(car.x - x) < 3 && Math.abs(car.z - z) < 3,
          )
        ) {
          const yaw = Math.atan2(-a.c * side, -a.s * side)
          const vehicle = { ...car, yaw, angle: yaw, salt: plot.salt }
          bays.push(vehicle)
          for (const d of [-1.42, 0, 1.42])
            solids.push([car.x + a.c * d, car.z + a.s * d, 0.91, 0.91, vehicle])
          plot.bay = true
        }
        if (!plot.bay)
          for (let k = -4.8; k < 5; k += 0.6) {
            const f = point(u + k, v + side * 0.91)
            solids.push([f.x, f.z, 0.29, 0.29])
          }
        bucket(p).push(plot)
      }
    }
  }
  paint.mesh(group, undefined, false)
  function build(rows) {
    const m = new Batch(),
      garden = new Batch(),
      g = new T.Group(),
      plants = grove(g, rand(rows[0].a.seed))
    for (const {
      a,
      u,
      v,
      side,
      p,
      salt,
      bay,
      crossing,
      at,
      curb: edge,
    } of rows) {
      if (edge) {
        curb(m, edge)
        continue
      }
      const { point, width, c, s } = a
      const quad = (batch, l, r, start, end, h, color) => {
        const pt = (x, y) => {
          const p = point(x, y)
          return [p.x, h, p.z]
        }
        batch.quad(pt(l, start), pt(l, end), pt(r, end), pt(r, start), color)
      }
      if (crossing) {
        for (let j = -width / 2 + 0.7; j < width / 2 - 0.45; j += 0.94)
          quad(m, at - 1.36, at + 1.36, j, j + 0.44, -0.004, 0xece8d9)
        continue
      }
      const r = rand(salt)
      // Concrete drive apron in the opening between planted frontages.
      quad(
        m,
        u - 7.92,
        u - 5.74,
        side * (width * 0.5 + 0.1),
        v + side * 4.2,
        -0.036,
        0xb6b1a5,
      )
      const lo = side * (width / 2 + (bay ? 2.23 : 2.66))
      quad(
        garden,
        u - 5.7,
        u + 5.7,
        lo,
        v + side * 2.3,
        -0.029,
        r() < 0.42 ? 0xbcc795 : 0x94ab79,
      )
      for (let k = 0; k < 6; k++)
        quad(
          m,
          u - 5 + 2 * k,
          u - 4.982 + 2 * k,
          lo,
          side * (width / 2 + 0.18),
          -0.031,
          0xa09587,
        )
      for (let k = 0; k < 14; k++) {
        const t = point(u - 5.2 + k * 0.8, v + side * (1.04 + r() * 0.72))
        plants.at(t.x, -0.09, t.z, 0.51 + r() * 0.72, 0.47 + r() * 0.37, 4)
      }
      if (r() < 0.6)
        plants.at(
          p.x,
          -0.18,
          p.z,
          4.4 + r() * 5,
          0.61 + r() * 0.2,
          streetTreeKind(config, p.x, p.z, Math.floor(r() * 4)),
        )
      if (bay) continue
      const color = r() < 0.5 ? 0x815a43 : 0xe5dbca
      const box = (du, y, dv, w, h, d, col) => {
        const t = point(u + du, v + dv * side)
        m.box(t.x, y, t.z, w, h, d, col, Math.atan2(-s, c))
      }
      for (let k = 0; k <= 4; k++)
        box(-4.9 + k * 2.45, 0.43, 0.97, 0.124, 0.94, 0.126, color)
      for (let k = 0; k < 4; k++)
        box(0, 0.19 + k * 0.193, 0.91, 9.9, 0.153, 0.061, color)
      box(-4.85, 0.51, 0.44, 0.113, 1.09, 0.12, 0x645242)
      box(-4.85, 1.11, 0.4, 0.38, 0.265, 0.48, 0x2b3e43)
      box(-4.85, 1.12, 0.152, 0.314, 0.056, 0.024, 0x121b22)
      box(-4.64, 1.23, 0.37, 0.033, 0.19, 0.07, 0xb44d3a)
    }
    m.mesh(g)
    if (garden.p.length) paving(garden, g, turf)
    plants.build()
    group.add(g)
    return g
  }
  let last = ''
  const active = new Map()
  return (x, z) => {
    const i = Math.floor(x / 20),
      j = Math.floor(z / 20)
    if (last === i + '/' + j) return
    last = i + '/' + j
    const visible = new Set()
    for (
      let u = Math.floor((x - 224) / 150);
      u <= Math.floor((x + 224) / 150);
      u++
    )
      for (
        let w = Math.floor((z - 224) / 150);
        w <= Math.floor((z + 224) / 150);
        w++
      ) {
        const id = u + '/' + w
        if (!cells.has(id)) continue
        visible.add(id)
        if (!active.has(id)) active.set(id, build(cells.get(id)))
      }
    for (const [key, g] of active)
      if (!visible.has(key)) {
        group.remove(g)
        g.traverse((o) => {
          if (o.geometry && !o.geometry.userData.shared) o.geometry.dispose()
          if (o.isInstancedMesh) o.dispose()
        })
        active.delete(key)
      }
    drawCars(bays, x, z)
  }
}
