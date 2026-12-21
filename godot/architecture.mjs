// Opening, entrance and wall records for the native architecture pass.
//
//   node godot/architecture.mjs <generated-project> [style.json]
//
// The baked sections hold every building as Batch.box runs of 36 vertices
// (src/geometry.js). This step reads them back as boxes, finds what stands
// against each backing band and writes neutral records the engine module
// builds from: res://addons/anka_world/architecture. Nothing here draws.
// A place that already knows its openings writes the same records directly.
//
// Frames: scene metres, +Y up. A yaw turns about +Y as Batch.box and
// Godot's Basis(Vector3.UP, yaw) do: local +X is (cos, 0, -sin) and local
// +Z, the way an opening faces, is (sin, 0, cos).
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { gzipSync } from 'node:zlib'
import { pathToFileURL } from 'node:url'
import assert from 'node:assert/strict'

export const VERSION = 1
const EPS = 2e-3

// ---- baked sections -------------------------------------------------

export function readGlb(bytes) {
  assert.equal(bytes.toString('ascii', 0, 4), 'glTF')
  const length = bytes.readUInt32LE(12)
  const model = JSON.parse(bytes.toString('utf8', 20, 20 + length))
  const bin = bytes.subarray(20 + length + 8)
  return { model, bin }
}

export function accessor({ model, bin }, index) {
  const a = model.accessors[index]
  const view = model.bufferViews[a.bufferView]
  const size = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4 }[a.type]
  const start = bin.byteOffset + (view.byteOffset ?? 0) + (a.byteOffset ?? 0)
  const stride = view.byteStride ?? 0
  const kinds = { 5126: [Float32Array, 1], 5123: [Uint16Array, 65535], 5121: [Uint8Array, 255] }
  assert(kinds[a.componentType], 'Unsupported accessor type ' + a.componentType)
  const [Kind, scale] = kinds[a.componentType]
  const step = stride || size * Kind.BYTES_PER_ELEMENT
  const out = new Float32Array(a.count * size)
  if (step === size * Kind.BYTES_PER_ELEMENT && start % Kind.BYTES_PER_ELEMENT === 0) {
    const raw = new Kind(bin.buffer, start, a.count * size)
    if (scale === 1) out.set(raw)
    else for (let i = 0; i < raw.length; i++) out[i] = raw[i] / scale
  } else {
    const data = new DataView(bin.buffer, start)
    const read = { 5126: 'getFloat32', 5123: 'getUint16', 5121: 'getUint8' }[a.componentType]
    for (let i = 0; i < a.count; i++)
      for (let k = 0; k < size; k++)
        out[i * size + k] = data[read](i * step + k * Kind.BYTES_PER_ELEMENT, true) / scale
  }
  return { data: out, size, count: a.count }
}

// Batch.box emits front, back, left, right, top, bottom as two triangles
// each. Twelve shared corners identify a run of 36 vertices as one box.
export function boxes(points, colors = null, colorSize = 3) {
  const same = (i, j) =>
    Math.abs(points[i * 3] - points[j * 3]) < EPS &&
    Math.abs(points[i * 3 + 1] - points[j * 3 + 1]) < EPS &&
    Math.abs(points[i * 3 + 2] - points[j * 3 + 2]) < EPS
  const at = (i) => [points[i * 3], points[i * 3 + 1], points[i * 3 + 2]]
  const count = points.length / 3
  const out = []
  let loose = 0
  let i = 0
  while (i + 36 <= count) {
    // front d0 c g | d0 g k, back b a e | b e f, left a d0 k | a k e,
    // right c b f | c f g, top k g f | k f e, bottom a b c | a c d0.
    const box =
      same(i + 12, i + 7) && same(i + 13, i) && same(i + 14, i + 5) &&
      same(i + 17, i + 8) && same(i + 18, i + 1) && same(i + 19, i + 6) &&
      same(i + 20, i + 11) && same(i + 23, i + 2) && same(i + 24, i + 5) &&
      same(i + 25, i + 2) && same(i + 30, i + 7) && same(i + 31, i + 6)
    if (!box) {
      loose += 6
      i += 6
      continue
    }
    const a = at(i + 7), b = at(i + 6), d0 = at(i), e = at(i + 8), g = at(i + 2)
    const w = Math.hypot(b[0] - a[0], b[2] - a[2])
    const d = Math.hypot(d0[0] - a[0], d0[2] - a[2])
    // A box with no width still has a depth to take its heading from.
    const yaw = w > 1e-4
      ? Math.atan2(-(b[2] - a[2]), b[0] - a[0])
      : Math.atan2(d0[0] - a[0], d0[2] - a[2])
    out.push({
      first: i,
      c: [(a[0] + g[0]) / 2, (a[1] + g[1]) / 2, (a[2] + g[2]) / 2],
      w, h: e[1] - a[1], d, yaw,
      color: colors
        ? [colors[i * colorSize], colors[i * colorSize + 1], colors[i * colorSize + 2]]
        : [1, 1, 1],
    })
    i += 36
  }
  return { boxes: out, loose: loose + (count - i) }
}

// ---- geometry helpers ------------------------------------------------

const axisX = (yaw) => [Math.cos(yaw), -Math.sin(yaw)]
const axisZ = (yaw) => [Math.sin(yaw), Math.cos(yaw)]
const round = (v, n = 4) => Math.round(v * 10 ** n) / 10 ** n

function local(box, p) {
  const dx = p[0] - box.c[0], dz = p[2] - box.c[2]
  const cs = Math.cos(box.yaw), sn = Math.sin(box.yaw)
  return [dx * cs - dz * sn, p[1] - box.c[1], dx * sn + dz * cs]
}
function inside(box, p, margin = 0) {
  const q = local(box, p)
  return (
    Math.abs(q[0]) <= box.w / 2 + margin &&
    Math.abs(q[1]) <= box.h / 2 + margin &&
    Math.abs(q[2]) <= box.d / 2 + margin
  )
}
// Half extent of a box along a horizontal unit direction it is square to.
function reach(box, n) {
  const x = axisX(box.yaw), z = axisZ(box.yaw)
  const ax = Math.abs(x[0] * n[0] + x[1] * n[1])
  const az = Math.abs(z[0] * n[0] + z[1] * n[1])
  return (ax * box.w + az * box.d) / 2
}
function square(box, n) {
  const x = axisX(box.yaw)
  const along = Math.abs(x[0] * n[0] + x[1] * n[1])
  return along > 0.9995 || along < 0.03
}

class Grid {
  constructor(cell = 6) {
    this.cell = cell
    this.cells = new Map()
  }
  key(i, k) {
    return i * 65536 + k
  }
  add(box, value) {
    const r = Math.hypot(box.w, box.d) / 2
    const c = this.cell
    for (let i = Math.floor((box.c[0] - r) / c); i <= Math.floor((box.c[0] + r) / c); i++)
      for (let k = Math.floor((box.c[2] - r) / c); k <= Math.floor((box.c[2] + r) / c); k++) {
        const key = this.key(i, k)
        if (!this.cells.has(key)) this.cells.set(key, [])
        this.cells.get(key).push(value)
      }
  }
  near(p) {
    return this.cells.get(this.key(Math.floor(p[0] / this.cell), Math.floor(p[2] / this.cell))) ?? []
  }
}

// A stable fraction from a place, so a rebuilt cache varies the same way.
export function seedOf(x, z, salt = 0) {
  const v = Math.sin(Math.round(x * 10) * 12.9898 + Math.round(z * 10) * 78.233 + salt * 37.719) * 43758.5453
  return v - Math.floor(v)
}

// ---- survey ----------------------------------------------------------

// What a section's boxes say about its buildings. `soups` is a list of
// { role: 'glass' | 'wall' | 'solid', boxes } in bake order. Rules are
// geometric: no colour, index or place is read. `storey` is the region's
// floor to floor height, which numbers the levels above a lot.
export function survey(soups, origin = [0, 0, 0], storey = 3.21) {
  const solids = []
  for (const soup of soups)
    if (soup.role !== 'glass') for (const box of soup.boxes) solids.push({ ...box, role: soup.role })
  const panes = soups.filter((s) => s.role === 'glass').flatMap((s) => s.boxes)

  // A building stands on a deep foundation block that reaches well below
  // its lot. Its top is the level everything else is measured from.
  // A tall main volume standing on its own foundation is not a second lot.
  const lots = []
  for (const b of solids
    .filter((b) => b.role === 'wall' && b.h >= 8 && b.w >= 3 && b.d >= 3)
    .sort((a, b) => a.c[1] + a.h / 2 - (b.c[1] + b.h / 2))) {
    if (lots.some((lot) => Math.hypot(lot.box.c[0] - b.c[0], lot.box.c[2] - b.c[2]) < 2)) continue
    lots.push({
      box: b, pad: b.c[1] + b.h / 2,
      id: 'lot:' + round(b.c[0] + origin[0], 1) + ':' + round(b.c[2] + origin[2], 1),
      seed: seedOf(b.c[0] + origin[0], b.c[2] + origin[2]),
    })
  }
  const lotGrid = new Grid(24)
  for (const lot of lots) lotGrid.add(lot.box, lot)
  // `below` also takes what is part of the foundation itself.
  const lotOf = (p, below = false) => {
    let best = null
    for (const lot of lotGrid.near(p)) {
      const q = local(lot.box, p)
      if (Math.abs(q[0]) > lot.box.w / 2 + 1.2 || Math.abs(q[2]) > lot.box.d / 2 + 1.2) continue
      if (p[1] > lot.pad + 40 || p[1] < lot.pad - (below ? lot.box.h : 1)) continue
      if (!best || lot.pad > best.pad) best = lot
    }
    return best
  }

  const grid = new Grid(6)
  solids.forEach((box, index) => grid.add(box, index))

  // Each pane faces away from the band it is fixed to.
  const report = { panes: panes.length, unbacked: 0, ambiguous: 0, small: 0, screened: 0 }
  const bands = new Map()
  for (const pane of panes) {
    const thin = Math.min(pane.w, pane.d)
    const wide = Math.max(pane.w, pane.d)
    if (thin > 0.12 || wide < 0.32 || pane.h < 0.38) {
      report.small++
      continue
    }
    const through = pane.d <= pane.w ? axisZ(pane.yaw) : axisX(pane.yaw)
    const backed = []
    for (const sign of [1, -1]) {
      const probe = [
        pane.c[0] - sign * through[0] * (thin / 2 + 0.05),
        pane.c[1],
        pane.c[2] - sign * through[1] * (thin / 2 + 0.05),
      ]
      let back = -1
      const n = [sign * through[0], sign * through[1]]
      const face = pane.c[0] * n[0] + pane.c[2] * n[1] + thin / 2
      for (const index of grid.near(probe)) {
        const box = solids[index]
        if (!square(box, n) || !inside(box, probe)) continue
        // A band stands behind the whole width of its pane. A glazing bar
        // across a pane that already has its own casing does not.
        const along = [n[1], -n[0]]
        const off = Math.abs((pane.c[0] - box.c[0]) * along[0] + (pane.c[2] - box.c[2]) * along[1])
        if (box.h < pane.h * 0.6 || off + wide / 2 > reach(box, along) + 0.05) continue
        // The pane stands in front of its band, never inside a larger mass.
        const proud = face - (box.c[0] * n[0] + box.c[2] * n[1] + reach(box, n))
        if (proud < 0.005 || proud > 0.3) continue
        if (back < 0 || reach(box, n) < reach(solids[back], n)) back = index
      }
      if (back >= 0) backed.push({ back, n })
    }
    if (!backed.length) {
      report.unbacked++
      continue
    }
    // Covered on both sides, the pane is fixed to the thicker one and the
    // thinner is a screen hung in front of it.
    let found = backed[0]
    if (backed.length === 2) {
      const [a, b] = backed.map((s) => reach(solids[s.back], s.n))
      if (Math.abs(a - b) < 0.02) {
        report.ambiguous++
        continue
      }
      found = backed[a > b ? 0 : 1]
      report.screened++
    }
    const turn = ((Math.round((Math.atan2(found.n[0], found.n[1]) - solids[found.back].yaw) / (Math.PI / 2)) % 4) + 4) % 4
    const key = found.back + ':' + turn
    if (!bands.has(key)) bands.set(key, { back: found.back, n: found.n, panes: [], screened: backed.length === 2 })
    bands.get(key).panes.push(pane)
  }

  const runs = []
  const doors = []
  for (const band of bands.values()) {
    const back = solids[band.back]
    const n = band.n
    const yaw = Math.atan2(n[0], n[1])
    const u = axisX(yaw)
    const backFace = back.c[0] * n[0] + back.c[2] * n[1] + reach(back, n)
    const half = reach(back, [u[0], u[1]])
    const centre = back.c[0] * u[0] + back.c[2] * u[1]
    const span = (box) => {
      const mid = box.c[0] * u[0] + box.c[2] * u[1]
      const r = reach(box, [u[0], u[1]])
      return [mid - r, mid + r]
    }
    const front = (box) => box.c[0] * n[0] + box.c[2] * n[1] + reach(box, n)
    const elements = band.panes.map((box) => {
      const [u0, u1] = span(box)
      return { u0, u1, y0: box.c[1] - box.h / 2, y1: box.c[1] + box.h / 2, face: front(box), kind: 'glass' }
    })
    const glassFace = Math.max(...elements.map((e) => e.face))
    // Whatever else stands against the same band between its ends: a
    // door leaf, a solid panel. A screen hung over glass is left alone.
    const seen = new Set()
    const steps = Math.max(2, Math.ceil(half / 1.5))
    for (let k = -steps; k <= steps; k++) {
      const p = [
        back.c[0] + (u[0] * k * half) / steps + n[0] * (reach(back, n) + 0.05),
        back.c[1],
        back.c[2] + (u[1] * k * half) / steps + n[1] * (reach(back, n) + 0.05),
      ]
      for (const index of grid.near(p)) seen.add(index)
    }
    for (const index of seen) {
      const box = solids[index]
      if (index === band.back || !square(box, n)) continue
      const depth = reach(box, n) * 2
      const [u0, u1] = span(box)
      const y0 = box.c[1] - box.h / 2, y1 = box.c[1] + box.h / 2
      if (depth > 0.3 || u1 - u0 < 0.5 || box.h < 1.8) continue
      if (u0 < centre - half - 0.05 || u1 > centre + half + 0.05) continue
      if (Math.min(y1, back.c[1] + back.h / 2) - Math.max(y0, back.c[1] - back.h / 2) < 1.5) continue
      const face = front(box)
      const rear = face - depth
      if (face < backFace + 0.01 || rear > backFace + 0.1) continue
      const covered = elements.some(
        (e) => e.kind === 'glass' && Math.min(e.u1, u1) - Math.max(e.u0, u0) > 0.5 * Math.min(e.u1 - e.u0, u1 - u0),
      )
      if (covered) continue
      elements.push({ u0, u1, y0, y1, face, kind: 'panel', wood: box.role === 'solid' })
    }
    elements.sort((a, b) => a.u0 - b.u0)
    const first = elements[0].u0
    const sill = Math.min(...elements.filter((e) => e.kind === 'glass').map((e) => e.y0))
    const head = Math.max(...elements.filter((e) => e.kind === 'glass').map((e) => e.y1))
    const point = (uu, y, out) => [u[0] * uu + n[0] * out, y, u[1] * uu + n[1] * out]
    const at = point(first, sill, glassFace)
    const lot = lotOf(back.c)
    const level = lot ? Math.max(0, Math.round((back.c[1] - back.h / 2 - lot.pad) / storey)) : -1
    const run = {
      at: at.map((v) => round(v)),
      yaw: round(yaw, 5),
      proud: round(glassFace - backFace),
      // The band behind, as far as it shows beyond the glass.
      band: [
        round(centre - half - first), round(centre + half - first),
        round(back.c[1] - back.h / 2 - sill), round(back.c[1] + back.h / 2 - sill),
      ],
      finish: back.color.map((v) => round(v)),
      lot: lot ? lot.id : null,
      level,
      seed: round(seedOf(at[0] + origin[0], at[2] + origin[2], Math.round(at[1] * 4))),
      ...(band.screened ? { screened: true } : {}),
      elements: elements.map((e) => ({
        kind: e.kind,
        u: [round(e.u0 - first), round(e.u1 - first)],
        v: [round(e.y0 - sill), round(e.y1 - sill)],
        out: round(e.face - glassFace),
        ...(e.wood ? { wood: true } : {}),
      })),
    }
    runs.push(run)
    // A way in: a leaf at lot level as tall as the glass beside it.
    if (lot && level === 0)
      for (const e of elements) {
        // Both source recipes hang the leaf proud of the glazing line.
        if (e.kind !== 'panel' || e.y1 - e.y0 < head - sill - 0.02 || e.face - glassFace < 0.02) continue
        if (e.u1 - e.u0 < 0.8 || e.u1 - e.u0 > 2.7 || e.y0 > lot.pad + 0.6) continue
        const mid = (e.u0 + e.u1) / 2
        doors.push({
          at: point(mid, e.y0, e.face).map((v) => round(v)),
          yaw: round(yaw, 5),
          width: round(e.u1 - e.u0),
          height: round(e.y1 - e.y0),
          recess: round(e.face - backFace),
          lot: lot.id,
          seed: round(seedOf(lot.box.c[0] + origin[0], lot.box.c[2] + origin[2], 7)),
        })
      }
  }
  runs.sort((a, b) => a.at[0] - b.at[0] || a.at[2] - b.at[2] || a.at[1] - b.at[1])
  doors.sort((a, b) => a.at[0] - b.at[0] || a.at[2] - b.at[2])
  report.runs = runs.length
  report.framed = runs.reduce((sum, r) => sum + r.elements.filter((e) => e.kind === 'glass').length, 0)
  report.panels = runs.reduce((sum, r) => sum + r.elements.filter((e) => e.kind === 'panel').length, 0)
  report.doors = doors.length
  report.lots = lots.length
  return { runs, doors, lots, lotOf, report }
}

// Where each wall vertex sits on its own box, for a finish that knows its
// edges: along the face and up from the foot in metres, the face's width
// and the box's height, then a seed for its building and one of its own.
// A cap has a negative height: its depth. Loose quads keep zeros and
// draw plain.
export function wallCoordinates(points, found, lotOf, origin = [0, 0, 0]) {
  const count = points.length / 3
  const place = new Float32Array(count * 4)
  const extra = new Float32Array(count * 2)
  for (const box of found) {
    const lot = lotOf(box.c, true)
    const own = seedOf(box.c[0] + origin[0], box.c[2] + origin[2], Math.round(box.c[1] * 4))
    const seed = lot ? lot.seed : own
    for (let k = 0; k < 36; k++) {
      const i = box.first + k
      const q = local(box, [points[i * 3], points[i * 3 + 1], points[i * 3 + 2]])
      const face = Math.floor(k / 6)
      let s, t, w, h
      if (face < 2) {
        s = face === 0 ? q[0] + box.w / 2 : box.w / 2 - q[0]
        t = q[1] + box.h / 2
        w = box.w
        h = box.h
      } else if (face < 4) {
        s = face === 2 ? q[2] + box.d / 2 : box.d / 2 - q[2]
        t = q[1] + box.h / 2
        w = box.d
        h = box.h
      } else {
        s = q[0] + box.w / 2
        t = q[2] + box.d / 2
        w = box.w
        h = -box.d
      }
      // A sliver a few centimetres across has no heading worth the name.
      // Keep its corners on its own face all the same.
      s = Math.min(Math.max(s, 0), w)
      t = Math.min(Math.max(t, 0), Math.abs(h))
      place.set([s, t, w, h], i * 4)
      extra.set([seed, own], i * 2)
    }
  }
  return { place, extra }
}

// ---- one generated project --------------------------------------------

export function sectionSoups(bytes, specs) {
  const glb = readGlb(bytes)
  const soups = []
  for (const mesh of glb.model.meshes)
    for (const primitive of mesh.primitives) {
      const spec = specs[glb.model.materials[primitive.material]?.name]
      if (!spec || primitive.indices !== undefined) continue
      // Opaque, lit parts only: plaster, timber, stone, concrete.
      const role = spec.kind === 'glass' ? 'glass' : spec.kind === 'wall' ? 'wall'
        : spec.kind === 'solid' && !spec.unlit && !spec.transparent && !spec.alpha ? 'solid' : null
      if (!role) continue
      const position = accessor(glb, primitive.attributes.POSITION)
      if (position.count % 6) continue
      const color = primitive.attributes.COLOR_0 !== undefined ? accessor(glb, primitive.attributes.COLOR_0) : null
      const found = boxes(position.data, color?.data, color?.size)
      soups.push({ role, points: position.data, ...found })
    }
  return soups
}

// `style` is a regional pack such as regions/malibu_architecture.json. It
// travels with the records, so the game reads one file.
export function build(project, style = null, log = console.log) {
  const data = join(project, 'data')
  const world = JSON.parse(readFileSync(join(data, 'world.json'), 'utf8'))
  style ??= JSON.parse(readFileSync(new URL('./regions/malibu_architecture.json', import.meta.url), 'utf8'))
  const out = { version: VERSION, origin: world.origin, style, sections: {} }
  mkdirSync(join(data, 'architecture'), { recursive: true })
  const total = { panes: 0, framed: 0, panels: 0, runs: 0, doors: 0, lots: 0, unbacked: 0, ambiguous: 0, small: 0, wall_vertices: 0 }
  for (const part of world.parts) {
    const file = join(data, part.id + '.glb.bin')
    if (!existsSync(file)) continue
    const soups = sectionSoups(readFileSync(file), world.specs)
    if (!soups.some((s) => s.role !== 'solid' && s.boxes.length)) continue
    const found = survey(soups, world.origin, style.storey)
    const walls = soups.filter((s) => s.role === 'wall')
    const section = { runs: found.runs, doors: found.doors, report: found.report }
    // prepare_meshes takes one wall surface per section.
    if (walls.length === 1 && walls[0].boxes.length) {
      const coords = wallCoordinates(walls[0].points, walls[0].boxes, found.lotOf, world.origin)
      const raw = Buffer.concat([Buffer.from(coords.place.buffer), Buffer.from(coords.extra.buffer)])
      writeFileSync(join(data, 'architecture', part.id + '.bin'), gzipSync(raw, { level: 9 }))
      section.walls = { vertices: walls[0].points.length / 3, bytes: raw.length }
      total.wall_vertices += section.walls.vertices
    }
    out.sections[part.id] = section
    for (const key of Object.keys(found.report)) total[key] = (total[key] ?? 0) + found.report[key]
  }
  out.report = total
  writeFileSync(join(data, 'architecture.json'), JSON.stringify(out))
  log('Architecture records ' + JSON.stringify(total))
  return out
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const project = process.argv[2]
  assert(project && existsSync(join(project, 'data', 'world.json')), 'Usage: node godot/architecture.mjs <generated-project> [style.json]')
  build(project, process.argv[3] ? JSON.parse(readFileSync(process.argv[3], 'utf8')) : null)
}
