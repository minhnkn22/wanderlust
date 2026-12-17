// Roads and polygons both use the district's own metre frame. Subdivide by
// position, rather than distance along the road, where the cliffs turn back.
import { Group, ShapeUtils, Vector2 } from 'three'
import pack from './builder/cliffHouses.json' with { type: 'json' }
import { localIndex, deckLevel } from './blockGraph.js'
import { inParcel } from './townBlocks.js'
import { planBlockFace } from './builder/blockFaces.js'
import { walkPlan, townWalk } from './townWalks.js'
import { Lettering } from './shopfront.js'
import lettering from './builder/shopfronts.json' with { type: 'json' }
import { blockFaces } from './blockFaces.js'
import { Batch, rand } from './geometry.js'
import { WallBatch } from './wallBatch.js'
import { buildings } from './environment.js'
import { furnishBays, panes } from './glazing.js'
import { gardenFront, gardenPoint } from './builder/lotGardens.js'
import { dressGarden } from './lotGardens.js'
import { grove } from './chaparral.js'

const signs = [...lettering.tenants, ...lettering.reserved]
const paintCode = (code) => parseInt(code.slice(1), 16)
const cream = 0xf2ead7
const dark = 0x544e48
const radius = (b) => Math.max(...b.ring.map(([u, v]) => Math.hypot(u, v)))

export function cliffLots(site, data = pack) {
  if (data.version !== 1 || site.id !== data.id)
    throw Error('Unregistered coastal housing')
  const nearest = (x, z) => {
    const a = site.roadAt(x, z),
      b = site.link?.nearest(x, z)
    return b && b.dist < a.dist ? b : a
  }
  const lots = data.lots.map((row) => {
    const { x, z, ring } = row
    const street = nearest(x, z)
    const gap = Math.min(...ring.map(([a, b]) => nearest(x + a, z + b).dist))
    const s = site.s ?? data.s
    const lot = {
      ...row,
      extent: row.extent ?? radius(row),
      s,
      town: data.town,
      street,
      gap: gap - 4.4 + 7.4,
    }
    const y = site.ground(x, z) + 0.095
    const style = row.profile
      ? data.profiles?.[row.profile]
      : row.veranda || row.stone
        ? { ...data.style, families: ['board'], upper: 1 }
        : row.tower
          ? { ...data.style, families: ['court'] }
          : data.style
    if (!style) throw Error('Unknown frontage profile ' + row.profile)
    const plan = planBlockFace({ lot, y, street, style })
    if (plan.finish.family === 'board') {
      plan.finish.wall = [
        0xe5d1bd, 0xc5d2d0, 0xdac3a3, 0xd7c8b0, 0x98aca6, 0x9fafc4, 0xf2ebd7,
        0xd7b191,
      ][plan.finish.seed % 8]
    }
    if (lot.veranda) Object.assign(plan.finish, { wall: 0xf7f1df, cap: cream })
    if (lot.stone) Object.assign(plan.finish, { wall: 0xb29c82, cap: 0x644739 })
    if (lot.tower)
      Object.assign(plan.finish, {
        wall: 0xf6f3e9,
        cap: 0xcbdcd7,
        pitch: 4.05,
      })
    if (style.paints?.length)
      plan.finish.wall = paintCode(
        style.paints[plan.finish.seed % style.paints.length],
      )
    if (style.pitch) plan.finish.pitch = style.pitch
    if (style.trim) plan.finish.cap = paintCode(style.trim)
    if (style.ridge && plan.roof) plan.roof.color = paintCode(style.ridge)
    if (style.tenant && plan.shops) {
      const id = signs.findIndex((a) => a[1] === style.tenant)
      if (id < 0) throw Error('Unregistered sign ' + style.tenant)
      const [type, name, tag, bg, ink] = signs[id]
      Object.assign(plan.shops.units[0], {
        type,
        name,
        tag,
        bg,
        ink,
        id,
        awn: true,
        stripe: true,
      })
    }
    return { lot, y, street, style, plan, gap }
  })
  const near = localIndex(
    lots,
    ({ lot: b }) => [
      b.x - b.extent,
      b.z - b.extent,
      b.x + b.extent,
      b.z + b.extent,
    ],
    6,
  )
  const clear = (x, z, r, gardenEdge) => {
    if (data.profiles && site.coast.length && site.shore(x, z) < r) return false
    if (
      nearest(x, z).dist < (gardenEdge ? Math.max(7.23, 6.36 + r) : 7.32 + r) ||
      near(x, z).some((q) => inParcel(q.lot, x, z, r))
    )
      return false
    for (const p of site.cuts) {
      const v = (x - p.x) * Math.cos(p.angle) - (z - p.z) * Math.sin(p.angle)
      if (Math.abs(v) < 4.5 + r && Math.hypot(x - p.x, z - p.z) < 70)
        return false
    }
    return true
  }
  return { lots, clear }
}

// Give the existing garden planner a short tangent at the nearest curb.
// Preserve slopes, setbacks and shared porch origins on a curved street.
function tangent(site, street) {
  const dx = -Math.sin(street.angle),
    dz = -Math.cos(street.angle)
  const end = (t) => {
    const x = street.x + dx * t,
      z = street.z + dz * t
    return { x, z, y: site.ground(x, z), edges: [] }
  }
  return { from: end(-36), to: end(36), length: 72, dx, dz, width: 9.58 }
}

function frame(m, e) {
  const { x, y, z, s, c } = e
  const yaw = Math.atan2(-s, c)
  const pt = (u, h, v) => [x + c * u - s * v, y + h, z + s * u + c * v]
  const box = (u, h, v, w, H, D, col) =>
    m.box(...pt(u, h, v), w, H, D, col, yaw)
  const flat = (u, h, v, w, H, col) =>
    m.quad(
      pt(u - w / 2, h - H / 2, v),
      pt(u + w / 2, h - H / 2, v),
      pt(u + w / 2, h + H / 2, v),
      pt(u - w / 2, h + H / 2, v),
      col,
    )
  return { pt, box, flat }
}

// The general town renderer roofs regular quadrilaterals. Carry a gable
// across each remaining nonrectangular footprint without roofing courtyards.
// Split each ear on the fold before lifting to avoid the ridge sagging at
// diagonals. Vertical barge boards meet exactly the same points.
function crossRoof(m, { lot, plan, y, style }, detail) {
  if (plan.roof || lot.tower || plan.levels > 2 || !plan.face) return
  const base = y + plan.top
  const axis = plan.walls.reduce((a, b) => (a.w > b.w ? a : b))
  const points = plan.ring.map(([u, v]) => [
    lot.x + u,
    u * -axis.s + v * axis.c,
    lot.z + v,
  ])
  const xyz = points.map((p) => p[1])
  const hi = Math.max(...xyz),
    lo = Math.min(...xyz)
  if (hi - lo > 24 || axis.w > 34) return
  const half = (hi - lo) * 0.5,
    center = lo + half
  const rise = Math.min(
    lot.veranda ? 3.05 : 2.41,
    half * (lot.veranda ? 0.5 : 0.31 + 0.024 * (plan.finish.seed % 6)),
  )
  const tint = style.ridge
    ? paintCode(style.ridge)
    : plan.finish.family === 'tile'
      ? 0x904e3b
      : [0x635855, 0x555861, 0x706864, 0x514842][plan.finish.seed % 4]
  for (const p of points) p[1] -= center
  const lift = (p) => [
    p[0],
    base + 0.055 + rise * (1 - Math.abs(p[1]) / half),
    p[2],
  ]
  const join = (a, b) => {
    const t = a[1] / (a[1] - b[1])
    return [a[0] + t * (b[0] - a[0]), 0, a[2] + t * (b[2] - a[2])]
  }
  const faces = ShapeUtils.triangulateShape(
    points.map(([x, , z]) => new Vector2(x, z)),
    [],
  )
  for (const face of faces) {
    const tri = face.map((j) => points[j])
    for (const k of [1, -1]) {
      const clip = []
      for (let i = 0; i < 3; i++) {
        const a = tri.at(i - 1),
          b = tri[i]
        if (a[1] * b[1] < 0) clip.push(lift(join(a, b)))
        if (b[1] * k >= 0) clip.push(lift(b))
      }
      for (let j = 2; j < clip.length; j++)
        m.tri(clip[0], clip[j], clip[j - 1], tint)
    }
  }
  for (let i = 0; i < points.length; i++) {
    const a = points.at(i - 1),
      b = points[i]
    const row = a[1] * b[1] < 0 ? [a, join(a, b), b] : [a, b]
    const e = plan.walls.at(i - 1)
    const trace = (q, d) => [q[0] - 0.045 * e.s, q[1] - d, q[2] + 0.045 * e.c]
    for (let j = 1; j < row.length; j++) {
      const u = lift(row[j - 1]),
        v = lift(row[j])
      m.quad([u[0], base, u[2]], u, v, [v[0], base, v[2]], plan.finish.wall)
      if (detail)
        m.quad(
          trace(u, 0),
          trace(v, 0),
          trace(v, 0.153),
          trace(u, 0.153),
          lot.veranda ? cream : plan.finish.cap,
        )
    }
  }
  if (detail && axis.w > 6.5 && plan.finish.seed % 3 === 1) {
    const edge = plan.walls.find((e) => e.w >= 6 && e !== plan.face)
    if (edge) {
      const { box } = frame(m, edge)
      const h = plan.top + rise + 0.4
      box(0, h - 1, -0.87, 0.64, 2.05, 0.61, 0x926453)
      box(0, h, -0.87, 0.82, 0.14, 0.81, dark)
      box(0, h + 0.15, -0.87, 0.37, 0.22, 0.36, 0x575556)
    }
  }
}

function balcony(m, e, start, end, h, d, low) {
  const { box, flat } = frame(m, e),
    w = end - start,
    u = (end + start) * 0.5
  box(u, h, d * 0.5, w, 0.14, d, cream)
  box(u, h + 1, d - 0.03, w, 0.084, 0.113, cream)
  flat(u, h + 0.184, d - 0.026, w, 0.079, cream)
  const n = Math.ceil(w / (low ? 0.38 : 0.155))
  for (let j = 0; j <= n; j++)
    flat(start + (j * w) / n, h + 0.58, d - 0.05, 0.052, 0.83, cream)
  for (const side of [start, end]) {
    box(side, h + 0.53, d - 0.04, 0.14, 1.1, 0.14, cream)
    box(side, h + 1, d * 0.5, 0.082, 0.08, d, cream)
  }
}

// Double verandas, bracketed cornices and a projecting two-storey bay.
function veranda(m, g, { plan, lot }, low) {
  const e = plan.face
  if (!e || e.w < 5.7) return
  const { box, pt, flat } = frame(m, e)
  const half = e.w * 0.5 - 0.11,
    top = plan.top,
    p = top * 0.5
  const split = -half + Math.min(3.04, half * 0.92)
  for (let j = 0; j < 2; j++) {
    const h = 0.21 + p * j
    balcony(m, e, split, half, h, 1.78, low)
    if (!j)
      for (const x of [split, half, (split + half) * 0.5]) {
        box(x, h + p * 0.5, 1.68, 0.116, p, 0.116, cream)
        box(x, h + p - 0.23, 1.68, 0.223, 0.33, 0.19, cream)
      }
    const ptBay = (i, k) =>
      pt(
        ...[
          [-half, k, 0.03],
          [-half + 0.54, k, 1.26],
          [split - 0.54, k, 1.26],
          [split, k, 0.03],
        ][i],
      )
    for (let i = 0; i < 3; i++) {
      const q = (t, r) =>
        ptBay(i, r).map((v, k) => v * (1 - t) + ptBay(i + 1, r)[k] * t)
      for (const [a, b] of [
        [h - 0.27, h + 0.51],
        [h + p - 0.69, h + p - 0.05],
      ])
        m.quad(q(0, a), q(1, a), q(1, b), q(0, b), cream)
      g.quad(
        q(0, h + 0.51),
        q(1, h + 0.51),
        q(1, h + p - 0.69),
        q(0, h + p - 0.69),
        0x426072,
      )
      for (const x of [0, 1]) m.box(...q(x, h + p * 0.5), 0.14, p, 0.146, cream)
      for (const height of [h + 0.5, h + p - 0.69, h + p * 0.54])
        m.pole(q(0, height), q(1, height), 0.039, 0.039, cream, 4)
    }
  }
  const centre = (-half + split) / 2
  const left = pt(-half - 0.2, top + 0.22, 1.48),
    right = pt(split + 0.18, top + 0.22, 1.48),
    peak = pt(centre, top + 1.39, 1.48)
  m.tri(left, right, peak, cream)
  for (const [a, b] of [
    [left, peak],
    [peak, right],
  ]) {
    const back = (q) => [q[0] + 1.56 * e.s, q[1], q[2] - 1.56 * e.c]
    m.quad(a, b, back(b), back(a), dark)
    m.pole(a, b, 0.094, 0.094, cream, 5)
  }
  flat(centre, top + 0.58, 1.5, 0.37, 0.467, 0x98917c)
  box(0, top + 0.052, 0.64, e.w + 0.42, 0.21, 1.65, cream)
  if (!low)
    for (let x = -half; x < half; x += 0.38)
      box(x, top - 0.11, 1.22, 0.134, 0.275, 0.305, cream)
  if (lot.veranda)
    for (const a of plan.walls) {
      if (a.w < 13) continue
      const t = frame(m, a)
      t.box(0, top, 0.08, a.w + 0.2, 0.19, 0.48, cream)
      for (let u = -a.w / 2 + 0.29; u < a.w / 2; u += 0.68)
        t.box(u, top - 0.19, 0.164, 0.143, 0.34, 0.195, cream)
    }
}

// A mapped tower. Continuous open access balconies with blue doors on the
// street side, a glazed turquoise grid toward the beach.
function seaTower(m, { plan, lot, y }, low) {
  const { top, levels } = plan,
    h = top / levels
  m.box(lot.x, y + top + 1, lot.z, 5.3, 2.02, 4.1, cream, -0.27)
  for (const e of plan.walls) {
    const { pt, flat, box } = frame(m, e)
    const w = e.w
    const front = e.s < 0
    box(0, top + 0.155, 0, w, 0.36, 0.35, cream)

    m.quad(
      pt(-w / 2, -14, 0),
      pt(-w / 2, -3, 0),
      pt(w / 2, -3, 0),
      pt(w / 2, -14, 0),
      0x8c7d6d,
    )
    if (w < 9 || Math.abs(e.s) < 0.72) continue
    const n = Math.round(w / 4)
    for (let i = 0; i < levels; i++) {
      const b = i * h
      box(0, b + 0.025, 0.479, w, 0.16, 1.08, cream)
      flat(0, b + 0.943, 1.01, w, 0.97, front ? 0x398391 : 0xc5d7d8)
      flat(0, b + 1.414, 1.025, w, 0.069, cream)
      if (!front)
        for (let j = 0; j < n; j++) {
          const x = w * ((j + 0.5) / n - 0.5)
          flat(x, b + 1.24, 0.12, 0.97, 2.31, 0x2880a2)
          if (!low) flat(x + 0.86, b + 1.94, 0.12, 0.162, 0.344, 0xdb9f75)
        }
    }
    for (let j = 0; j <= n; j++)
      box(w * (j / n - 0.5), top * 0.5, 1.039, 0.214, top, 0.19, cream)
  }
}

// Roof monitors, rolled trim, vent stacks and beam ends on old industrial
// shells. Keep their silhouette through a detail change. The raised fascia
// and sun shades of the shops below come from the shared shopfront atlas.
function industrial(m, { plan, street }, near, low) {
  const { face, finish, top, walls, shops } = plan
  const trim = finish.seed % 3 ? 0xe7deca : 0x415354
  const iron = 0x525853
  for (const e of walls) {
    if (e.w < 4.8) continue
    const { box, pt, flat } = frame(m, e)
    box(0, top + 0.064, 0, e.w + 0.1, 0.148, 0.45, trim)
    if (!near || low || (street.z - e.z) * e.c - (street.x - e.x) * e.s < -1)
      continue
    const base = e === face && shops ? shops.level : 0
    for (const k of [-1, 1]) {
      const x = k * (e.w / 2 - 0.12)
      flat(x, (top + base) / 2, 0.084, 0.16, top - base, trim)
      if (top - base > 1) {
        m.pole(
          pt(x, base, 0.184),
          pt(x, top - 0.27, 0.184),
          0.068,
          0.068,
          iron,
          5,
        )
        m.pole(
          pt(x, top - 0.27, 0.184),
          pt(x, top, 0.04),
          0.063,
          0.063,
          iron,
          5,
        )
      }
    }
    if (top - base > 1) {
      flat(0, top - 0.19, 0.045, e.w, 0.23, trim)
      for (let u = -e.w / 2 + 0.21; u < e.w / 2; u += 1.24)
        box(u, top - 0.2, 0.101, 0.091, 0.28, 0.49, iron)
    }
  }
  if (!face || face.w < 8 || plan.roof) return
  const { box, pt, flat } = frame(m, face)
  const span = Math.min(16, face.w * 0.62)
  if (finish.seed % 3 && top >= 5.7) {
    const tint = finish.seed % 2 ? 0x656965 : 0x744939
    box(0, top + 0.68, -3.6, span, 1.35, 3.16, tint)
    for (const k of [1, -1]) {
      const side = -3.6 + k * 1.85
      m.quad(
        pt(-span / 2 - 0.15, top + 1.38, side),
        pt(span / 2 + 0.15, top + 1.38, side),
        pt(span / 2 + 0.15, top + 1.97, -3.6),
        pt(-span / 2 - 0.15, top + 1.97, -3.6),
        iron,
      )
      const end = (k * span) / 2
      m.tri(
        pt(end, top + 1.34, -5.2),
        pt(end, top + 1.93, -3.6),
        pt(end, top + 1.34, -2),
        tint,
      )
    }
    flat(0, top + 0.82, -1.986, span - 0.5, 0.683, 0x688283)
    const n = Math.ceil(span / 0.92)
    for (let i = 0; i <= n; i++)
      flat((i / n - 0.5) * (span - 0.38), top + 0.82, -1.95, 0.086, 0.744, trim)
  }
  if (finish.seed % 4 === 1) {
    const u = face.w * 0.32,
      height = top + 3.15
    m.pole(
      pt(u, top - 0.3, -1.22),
      pt(u, height, -1.22),
      0.395,
      0.286,
      0x7a5745,
      9,
    )
    for (const h of [height, height - 0.25])
      m.pole(pt(u, h, -1.22), pt(u, h + 0.085, -1.22), 0.38, 0.38, 0x544d46, 9)
  }
}

// A waterfront seafood hall can project over a drop in the shoreline.
// Continue the supports below the regular street foundation.
function wharf(m, { plan, y }, near) {
  for (const e of plan.walls) {
    if (e.w < 1.5) continue
    const { box, pt } = frame(m, e)
    const base = Math.min(-4, -y - 1.4)
    box(0, -2.79, -0.215, e.w, 0.45, 0.75, dark)
    const n = Math.ceil(e.w / 3.35)
    for (let i = 0; i < n; i++) {
      const u = e.w * (i / n - 0.5)
      m.pole(
        pt(u, base, -0.265),
        pt(u, -2.68, -0.265),
        0.269,
        0.222,
        0x453930,
        7,
      )
      if (near && i % 2 === 0)
        m.pole(
          pt(u, -3, -0.265),
          pt(u + e.w / n, Math.max(base, -5.3), -0.265),
          0.115,
          0.115,
          0x624f39,
          5,
        )
    }
  }
}

// Queen Anne cottage fronts with panelled bay windows. Fit the gables to
// the selected survey wall, including for an oblique or narrow corner lot.
function projectingGables(m, g, { plan, style, gap }, low) {
  const { top, finish, face: e } = plan
  const { box, pt, flat } = frame(m, e)
  const trim = finish.cap,
    roof = paintCode(style.ridge)
  const reach = Math.min(1.09, Math.max(0.49, gap - 8.76))
  const n = e.w > 12 ? 2 : 1,
    w = Math.min(4.68, e.w * 0.42)
  const rake = Math.min(3.18, w * 0.78)
  for (let i = 0; i < n; i++) {
    const centre = e.w * (i === 0 ? -0.24 : 0.24)
    const p = (u, h, d) => pt(centre + u, h, d)
    const ledge = (u, h, d, span, H, D, col) =>
      box(centre + u, h, d, span, H, D, col)
    const front = reach + 0.035
    ledge(0, top * 0.5, reach * 0.46, w, top + 0.1, reach, finish.wall)
    for (let j = 0; j < 2; j++) {
      const y = top * 0.5 * j,
        sill = y + 0.68,
        head = y + top * 0.5 - 0.44
      const gl = w / 2 - 0.265
      g.quad(
        p(-gl, sill, front),
        p(gl, sill, front),
        p(gl, head, front),
        p(-gl, head, front),
        0x7e8989,
      )
      for (const k of [-1, 1]) {
        ledge(
          k * (gl + 0.12),
          y + top * 0.25,
          front,
          0.185,
          top * 0.5,
          0.207,
          trim,
        )
        ledge(
          k * (gl + 0.12),
          head + 0.165,
          front + 0.04,
          0.232,
          0.268,
          0.234,
          cream,
        )
      }
      for (const k of [-1, -0.367, 0.367, 1])
        ledge(
          k * gl,
          (head + sill) / 2,
          front + 0.021,
          0.073,
          head - sill,
          0.085,
          trim,
        )
      for (const h of [sill - 0.021, head, head - 0.493])
        ledge(0, h, front + 0.021, gl * 2 + 0.12, 0.073, 0.093, trim)
      if (!low)
        for (let k = -5; k <= 5; k++)
          ledge(
            (k * gl) / 6,
            head - 0.25,
            front + 0.017,
            0.023,
            0.468,
            0.048,
            trim,
          )
      ledge(0, sill - 0.118, front + 0.009, w + 0.104, 0.113, 0.219, cream)
      ledge(0, y + 0.02, front, w + 0.24, 0.203, 0.269, cream)
      for (let k = -1; k <= 1; k++)
        flat(
          centre + k * w * 0.29,
          y + 0.278,
          front - 0.037,
          w * 0.247,
          0.19,
          cream,
        )
    }
    const apex = p(0, top + rake, front),
      half = w * 0.5 + 0.265
    m.tri(p(-half, top, front), p(half, top, front), apex, finish.wall)
    for (const k of [-1, 1]) {
      const a = p(k * half, top, front + 0.179),
        b = p(0, top + rake, front + 0.179)
      m.quad(a, b, p(0, top + rake, -4.1), p(k * half, top, -4.1), roof)
      m.pole(a, b, 0.136, 0.136, trim, 4)
      if (!low)
        for (let j = 1; j <= 6; j++) {
          const t = j / 7
          ledge(
            half * k * t,
            top + rake * (1 - t) - 0.12,
            front,
            0.132,
            0.28,
            0.191,
            trim,
          )
        }
    }
    const hw = w * 0.22
    flat(centre, top + 0.75, front + 0.067, hw * 2, 1.32, trim)
    for (const k of [-1, 1])
      flat(
        centre + k * hw * 0.445,
        top + 0.745,
        front + 0.076,
        hw * 0.79,
        1.154,
        0x425356,
      )
    ledge(0, top + 0.82, front + 0.086, hw * 1.81, 0.068, 0.045, trim)
    ledge(0, top + 0.021, front, w + 0.31, 0.171, 0.259, cream)
  }
  const u = e.w * 0.13
  // Central entry when two bays flank the door. A single projecting bay
  // leaves the group of sidelights and the porch on the other side.
  const door = n === 2 ? 0 : e.w * 0.197
  const radius = Math.min(1.52, e.w * 0.206)
  const canopy = reach + 0.14
  box(door, 1.41, 0.052, radius * 1.88, 2.884, 0.125, finish.wall)
  box(door, 1.16, 0.12, 1.16, 2.336, 0.085, trim)
  flat(door, 1.545, 0.181, 0.88, 1.209, 0x3e4a51)
  for (const i of [-1, 1]) {
    flat(door + i * 0.235, 0.52, 0.179, 0.388, 0.646, finish.wall)
    box(door + i * 0.6, 1.26, 0.175, 0.122, 2.535, 0.17, cream)
    box(door + i * 0.843, 1.51, 0.14, 0.344, 1.536, 0.104, 0x4d5f60)
    box(door + i * 0.843, 1.56, 0.219, 0.361, 0.066, 0.098, trim)
    const x = door + i * radius * 0.92
    box(x, 1.3, canopy - 0.09, 0.128, 2.62, 0.128, cream)
    box(x, 0.308, canopy - 0.09, 0.246, 0.684, 0.227, cream)
    box(x, 2.52, canopy - 0.09, 0.21, 0.264, 0.225, trim)
  }
  box(door + 0.425, 1.121, 0.23, 0.071, 0.204, 0.071, 0xd4a658)
  box(door, 0.029, canopy * 0.5, radius * 2.06, 0.183, canopy + 0.213, 0xcdbea6)
  box(door, 2.699, canopy * 0.5, radius * 2.08, 0.162, canopy + 0.263, cream)
  m.tri(
    pt(door - radius, 2.78, canopy),
    pt(door, 3.61, canopy),
    pt(door + radius, 2.78, canopy),
    finish.wall,
  )
  for (const k of [-1, 1]) {
    const x = door + radius * 1.106 * k
    const u = pt(x, 2.72, canopy + 0.13),
      v = pt(door, 3.65, canopy + 0.13)
    m.quad(u, v, pt(door, 3.65, 0), pt(x, 2.72, 0), roof)
    m.pole(u, v, 0.092, 0.092, trim, 4)
  }
  box(door, 2.815, canopy + 0.026, radius * 2, 0.087, 0.12, trim)
  for (const side of [-1, 1]) {
    const x = e.w * 0.495 * side
    box(x, top / 2, 0.032, 0.147, top, 0.132, trim)
  }

  const chimney = 0xa1583e
  box(u, top * 0.5 + 1.42, -2.67, 0.93, top + 3.67, 0.66, chimney)
  box(u, top + 3.28, -2.67, 1.07, 0.166, 0.817, 0xbd825f)
  for (const t of [-0.22, 0.22])
    box(u + t, top + 3.429, -2.67, 0.237, 0.255, 0.257, dark)
}

function ornament(m, g, r, low) {
  if (r.lot.tower) return seaTower(m, r, low)
  const { lot, plan, gap } = r,
    e = plan.face
  if (!e || gap > 32 || gap < (r.style.ridge ? 9 : 11)) return
  if (r.style.ridge && lot.veranda) return projectingGables(m, g, r, low)
  if (lot.veranda || lot.stone) return veranda(m, g, r, low)
  if (
    !plan.roof &&
    plan.levels === 2 &&
    e.w > 5.9 &&
    e.w < 18 &&
    plan.finish.seed % 3 !== 2
  ) {
    balcony(m, e, -e.w * 0.4, e.w * 0.4, plan.top * 0.5, 1.56, low)
    const { box } = frame(m, e)
    for (const k of [-1, 1])
      box(
        k * e.w * 0.4,
        plan.top * 0.25,
        1.46,
        0.136,
        plan.top * 0.5,
        0.142,
        cream,
      )
  }
}

// Tangent approximation is only used for planning. Project the paving and
// low planting back onto the district's ground profile at the actual plot.
function plot(yard, plants, frame, site, clear, low) {
  const offset = yard.p.length
  const { edge, left, right, walks, seed } = frame
  const sample = (x, z) => {
    const u = (x - edge.from.x) * edge.dx + (z - edge.from.z) * edge.dz
    return site.ground(x, z) - deckLevel(edge, u)
  }
  dressGarden(
    yard,
    { at: (x, y, z, ...rest) => plants.at(x, y + sample(x, z), z, ...rest) },
    frame,
    low,
  )
  const p = (u, h, v = 3.32) => gardenPoint(frame, u, v, h)
  if (walks.length && seed % 5 !== 0) {
    const timber = seed % 3 ? cream : 0x9e755a
    const [door] = walks
    const gate = door < 0.5 * (left + right) ? door + 1.14 : door - 1.14
    const [x, , z] = p(gate, 0)
    if (clear(x, z, 0.3)) {
      const angle = Math.atan2(-edge.dz, edge.dx)
      yard.box(...p(gate, 0.42), 0.16, 1.49, 0.16, timber, angle)
      yard.box(...p(gate, 1.15), 0.345, 0.3, 0.515, 0x39464c, angle)
      yard.box(...p(gate, 1.205, 3.05), 0.204, 0.039, 0.04, 0xb99763, angle)
    }
    if (seed % 2 === 0)
      for (const [a, b] of [
        [left, door - 1.01],
        [door + 1.01, right],
      ]) {
        if (b - a < 1.4) continue
        const count = Math.ceil((b - a) / 0.56)
        if (
          Array.from({ length: count + 1 }, (_, i) =>
            p(a + ((b - a) * i) / count, 0),
          ).some(([x, , z]) => !clear(x, z, 0.26))
        )
          continue
        const postCount = Math.ceil((b - a) / 2.04)
        for (let i = 0; i <= postCount; i++) {
          const u = a + (i * (b - a)) / postCount
          yard.box(...p(u, 0.31), 0.132, 1.18, 0.132, timber)
          yard.box(...p(u, 0.91), 0.152, 0.072, 0.152, timber)
        }
        for (const h of [0.24, 0.697])
          yard.quad(
            p(a, h - 0.041),
            p(a, h + 0.041),
            p(b, h + 0.041),
            p(b, h - 0.041),
            timber,
          )
        if (!low)
          for (let u = a + 0.13; u < b - 0.05; u += 0.162) {
            yard.tri(
              p(u, 0.868, 3.29),
              p(u - 0.054, 0.774, 3.29),
              p(u + 0.054, 0.774, 3.29),
              timber,
            )
            yard.quad(
              p(u - 0.054, 0.105, 3.29),
              p(u - 0.054, 0.774, 3.29),
              p(u + 0.054, 0.774, 3.29),
              p(u + 0.054, 0.105, 3.29),
              timber,
            )
          }
      }
  }
  const delta = new Map()
  for (let i = offset; i < yard.p.length; i += 3) {
    const x = yard.p[i],
      z = yard.p[i + 2],
      key = x + ',' + z
    if (!delta.has(key)) delta.set(key, sample(x, z))
    yard.p[i + 1] += delta.get(key)
  }
}

// Continue the paint scheme around exposed corners and the street-facing
// side return. Use the very same window pitch and base as WallBatch.
function casings(m, plants, r, site, clear, low) {
  const { plan, street } = r
  const { top, finish, face, walls, levels } = plan
  if (!face || levels > 2) return
  const timber = finish.family === 'board'
  const tint = [0x476173, 0x435952, 0x8b5448, 0x614b43][finish.seed % 4]
  for (const e of walls) {
    if (
      e === face ||
      e.w < 3.7 ||
      (street.z - e.z) * e.c - (street.x - e.x) * e.s < -2
    )
      continue
    const { pt, box, flat } = frame(m, e)
    const n = Math.max(1, Math.round(e.w / finish.pitch))
    const pitch = e.w / n
    if (timber) {
      box(0, top - 0.048, 0.149, e.w + 0.12, 0.178, 0.356, cream)
      for (const k of [-1, 1])
        flat(k * (e.w - 0.137) * 0.5, top * 0.5, 0.036, 0.136, top, cream)
      if (levels === 2 && finish.seed % 3 !== 0)
        flat(0, top * 0.5, 0.042, e.w, 0.127, cream)
      if (!low && finish.seed % 2 === 0) {
        for (let i = 0; i < levels; i++)
          for (let j = 0; j < n; j++) {
            const h = top / levels,
              y = h * (0.512 + i),
              H = h * 0.59
            for (const k of [-1, 1]) {
              const x = pitch * (j + 0.5 - n / 2 + k * 0.37)
              flat(x, y, 0.063, pitch * 0.14, H, tint)
              for (const t of [-1, 1])
                flat(x, y + t * H * 0.4, 0.075, pitch * 0.14, 0.055, dark)
            }
          }
      }
    }
    const step = Math.max(1, n / 6)
    for (let i = 0; i < n; i += step) {
      const [x, , z] = pt(pitch * (i + 0.5 - n / 2), 0, 0.886)
      if (!clear(x, z, 0.49)) continue
      plants.at(
        x,
        site.ground(x, z) - 0.095,
        z,
        0.83 + 0.35 * Math.sin(i + e.x),
        1.26,
        4,
      )
    }
  }
}

// Use the same six-metre street furniture planner as the town network.
// Each slab connects the shop sill to the back of the sidewalk. Keep
// the grade at the entrance even on the sloping blocks above the bay.
function forecourt(m, r, site, clear, low) {
  const {
    plan: { face: e, finish },
    street,
  } = r
  if (!e || e.w < 4.5 || e.setback > 14) return
  const { pt } = frame(m, e)
  const side = Math.sign(street.u),
    width = side === site.seaSide ? 8.62 : 7.24
  const a = pt(-e.w / 2, 0, 0),
    b = pt(e.w / 2, 0, 0)
  const left = site.roadAt(a[0], a[2]),
    right = site.roadAt(b[0], b[2])
  if (
    Math.abs(right.d - left.d) > 1.3 * e.w ||
    Math.abs(right.d - left.d) < 0.65 * e.w ||
    side * left.u < width ||
    side * right.u < width
  )
    return
  const count = Math.ceil(e.w / 1.68)
  const seam = (t) => {
    const d = left.d + (right.d - left.d) * t
    const p = site.at(d, side * width)
    const q = pt(e.w * (t - 0.5), 0.026, 0.032)
    return [[p.x, site.profile(d) + 0.111, p.z], q]
  }
  let l = seam(0)
  const floor = finish.seed % 2 ? 0xc4b5a2 : 0xbfb3a8
  for (let j = 0; j < count; j++) {
    const next = seam((j + 1) / count)
    m.quad(l[0], l[1], next[1], next[0], j % 5 === 2 ? 0xc2b7a8 : floor)
    if (!low && j) {
      const edge = seam((j + 0.015) / count)
      const lift = ([x, y, z]) => [x, y + 0.005, z]
      m.quad(lift(l[0]), lift(l[1]), lift(edge[1]), lift(edge[0]), 0x918677)
    }
    if (!j || j === count - 1) {
      const [a, b] = !j ? l : next
      m.quad(a, b, [b[0], b[1] - 1, b[2]], [a[0], a[1] - 1, a[2]], 0x97877b)
    }
    l = next
  }
  if (low || Math.abs(right.d - left.d) < 6.2) return
  const mid = (left.d + right.d) / 2
  const u = (width + 1.07) * side
  const p = site.at(mid, u)
  if (!clear(p.x, p.z, 1.005)) return
  const slab = (d) => () => {
    const q = site.at(d, u)
    return [q.x, site.profile(d) + 0.132, q.z]
  }
  const k = Math.floor(mid / 24) * 24
  for (const s of [k + 6, k + 12]) {
    const plan = walkPlan(s, side, r.style)
    if (!plan?.item || plan.banner || plan.well) continue
    townWalk(m, slab(mid - 3), slab(mid + 3), side, s, p.angle, r.style)
    break
  }
}

function footing(m, r, site) {
  const { lot, plan, y } = r
  const floor = site.terrainHeight
  if (!floor || r.style.pier) return
  // Avoid a floating corner wherever the street is above the rear lot line.
  const bottom =
    Math.min(...lot.ring.map(([u, v]) => floor(lot.x + u, lot.z + v))) - y
  if (bottom >= -2.98) return
  for (const e of plan.walls)
    frame(m, e).flat(0, (bottom - 3) / 2, 0, e.w, -bottom - 3, 0x81786c)
}

// Fragments use short solid strips so the contact ring follows the remaining
// masonry. Vary the crown along its length and leave broken piers at intervals.
function remnant(m, site, r) {
  const e = r.plan.walls.reduce((a, b) => (a.w > b.w ? a : b)),
    dice = rand(r.plan.finish.seed)
  const { pt } = frame(m, e)
  const n = Math.round(e.w / 0.86),
    len = e.w / n
  for (let i = 0; i < n; i++) {
    const [x, , z] = pt((i + 0.5) * len - e.w / 2, 0, -0.47)
    const h = 0.58 + dice() * 0.6 + (i % 5 === 0 ? 1.64 : 0)
    const y = site.terrainHeight(x, z)
    const ang = Math.atan2(-e.s, e.c)
    m.box(
      x,
      y + h / 2 - 0.135,
      z,
      len,
      h + 0.34,
      0.74,
      dice() < 0.5 ? 0xa18e76 : 0xa89989,
      ang,
    )
    m.box(x, y + h + 0.065, z, len, 0.135, 0.893, 0x917865, ang)
    if (i % 5 === 0)
      m.box(x, y + h + 0.24, z, 0.204, 0.36, 0.244, 0x644336, ang)
  }
}
function parkingApron(m, site, [x, z, width, length]) {
  const { angle } = site.roadAt(x, z)
  const c = Math.cos(angle),
    s = Math.sin(angle)
  function p(u, v, h = 0) {
    const a = x + c * u + s * v,
      b = z - s * u + c * v
    return [a, site.terrainHeight(a, b) + 0.078 + h, b]
  }
  const rows = Math.floor(length / 2.8)
  for (let i = 0; i < rows; i++) {
    const v = length * (i / rows - 0.5),
      w = length * ((i + 1) / rows - 0.5)
    for (const k of [-1, 1]) {
      const u = width * 0.5 * k
      m.quad(p(0, v), p(u, v), p(u, w), p(0, w), 0x726f6e)
      m.quad(
        p(u, v, 0.019),
        p(u - 4.93 * k, v, 0.019),
        p(u - 4.93 * k, v + 0.088, 0.019),
        p(u, v + 0.088, 0.019),
        0xd4cfc4,
      )
      m.box(
        ...p(u - 0.39 * k, (v + w) / 2, 0.073),
        0.22,
        0.172,
        1.93,
        0xcac1b1,
        angle,
      )
    }
  }
}

function block(root, cell, site, clear, low, detail) {
  const group = new Group()
  const walls = new WallBatch(low ? null : furnishBays),
    glass = new Batch(),
    labels = new Lettering(),
    yard = new Batch()
  let dice
  const plants = grove(group, () => dice())
  for (const shape of cell.yards) parkingApron(yard, site, shape)
  for (const r of cell.rows) {
    if (r.style.remnant) {
      remnant(walls, site, r)
      continue
    }
    const { lot, plan, gap } = r
    const near = detail && gap < 37
    blockFaces({
      ...r,
      shell: walls,
      glass,
      labels,
      detail: near && !lot.tower && !lot.veranda && !lot.stone,
    })
    crossRoof(walls, r, near)
    if (
      (!plan.shops && !r.style.works && near) ||
      lot.tower ||
      lot.veranda ||
      lot.stone
    )
      ornament(walls, glass, r, low || !near)
    if (lot.tower) continue
    if (r.style.works) industrial(walls, r, near, low)
    if (r.style.pier) wharf(walls, r, near)
    if (lot.profile && (gap > 32 || lot.extent > 15)) footing(walls, r, site)
    if (plan.shops || r.style.works || r.style.pier) {
      if (near) forecourt(yard, r, site, clear, low)
      continue
    }
    dice = rand(plan.finish.seed ^ 0x32cab3)
    const frame =
      near &&
      gap < 32 &&
      gardenFront(lot, tangent(site, r.street), r.style, clear)
    if (frame) plot(yard, plants, frame, site, clear, low)
    // Garden walls and the most visible plants stay anchored to the lot
    // seed through tier changes. Never extend a private plot over a cut.
    dice = rand(plan.finish.seed ^ 0x79c4)
    const { x, z, extent } = lot
    for (let i = 0; i < 3; i++) {
      const a = dice() * Math.PI * 2
      const u = x + Math.cos(a) * (extent + 2),
        v = z + Math.sin(a) * (extent + 2)
      const h = 4.65 + dice() * 5.5
      if (!clear(u, v, 1.9)) continue
      plants.at(
        u,
        site.ground(u, v) - 0.25,
        v,
        h,
        0.81 + (plan.finish.seed % 5) * 0.043,
        plan.finish.seed % 3,
      )
      break
    }
    if (!near) continue
    casings(walls, plants, r, site, clear, low)
    const e = plan.face
    if (!e) continue
    for (const side of [-1, 1]) {
      const g = e.w * 0.5 * side
      const d = Math.min(9, e.setback - 1)
      const p = (u, v) => [e.x + u * e.c - v * e.s, e.z + u * e.s + v * e.c]
      for (let i = 1.3; i < d; i += 0.973) {
        const [x, z] = p(g + 0.23 * side, i)
        if (!clear(x, z, 0.6)) continue
        plants.at(x, site.ground(x, z) - 0.03, z, 0.85 + dice() * 0.34, 0.76, 4)
      }
    }
  }
  walls.mesh(group, buildings)
  labels.flush(group)
  glass.mesh(group, panes, false)
  yard.mesh(group)
  plants.build()
  root.add(group)
  return group
}

export function cliffHouses(root, site, low = false, data = pack) {
  const { lots, clear } = cliffLots(site, data)
  const cells = new Map()
  const stride = 115
  function cellFor(x, z) {
    const i = Math.floor(x / stride),
      j = Math.floor(z / stride),
      key = i + ':' + j
    if (!cells.has(key))
      cells.set(key, {
        rows: [],
        yards: [],
        x: (i + 0.5) * stride,
        z: (j + 0.5) * stride,
      })
    return cells.get(key)
  }
  for (const r of lots) cellFor(r.lot.x, r.lot.z).rows.push(r)
  for (const shape of data.yards ?? [])
    cellFor(shape[0], shape[1]).yards.push(shape)
  let lastX = Infinity,
    lastZ = Infinity
  return (x, z) => {
    if (Math.hypot(x - lastX, z - lastZ) < 6) return
    lastX = x
    lastZ = z
    for (const cell of cells.values()) {
      const d = Math.hypot(cell.x - x, cell.z - z)
      const tier = d < (low ? 165 : 218) ? 2 : d < (low ? 415 : 625) ? 1 : 0
      if (tier === (cell.tier || 0)) continue
      if (cell.group) {
        root.remove(cell.group)
        for (const mesh of cell.group.children) mesh.geometry.dispose()
        cell.group = null
      }
      cell.tier = tier
      if (tier) cell.group = block(root, cell, site, clear, low, tier === 2)
    }
  }
}
