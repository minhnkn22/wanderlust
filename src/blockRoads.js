import { fixture } from './illumination.js'
// Sections meet at the same survey vertices as the drivable graph. A
// three- or four-way intersection gets a level apron shared by all legs.
import { Group } from 'three'
import { Batch, rand } from './geometry'
import { paving } from './world'
import { StreetSurface, townAsphalt, sidewalk } from './townPaving'
import { edges, blockAt, deckLevel, setback } from './blockGraph.js'
import { grove } from './chaparral'
import { plantStreets } from './blockLandscape.js'
import { lotHit } from './townBlocks.js'
import { branchAt } from './townNetwork.js'
import { project } from './drivePath.js'

const cream = 0xe0dbcd,
  edgeWhite = 0xddd9c6
const skin = 0.021
function paintEdge(e, road, walks, items) {
  const w = e.width / 2
  const begin = setback(e.from, e),
    end = e.length - setback(e.to, e)
  const pt = (d, u, h) => [
    e.from.x + d * e.dx - e.dz * u,
    deckLevel(e, d) + h,
    e.from.z + d * e.dz + e.dx * u,
  ]
  const seed = Math.floor(e.from.x + e.from.z) % 190
  function strip(batch, d, t, l, r, h, col = 0xffffff) {
    if (t <= d) return
    batch.patch?.(d, t, l, r, e.width, seed)
    batch.quad(pt(d, l, h), pt(t, l, h), pt(t, r, h), pt(d, r, h), col)
  }
  const throughStart = begin === 0
  const throughEnd = end === e.length
  const step = 6
  for (let d = begin; d < end; d += step) {
    const t = Math.min(d + step, end)
    strip(road, d, t, -w, w, skin)
    const part = d === begin || t === end
    for (const sign of [-1, 1]) {
      const u = sign * w
      // Vertical curb face, cap, score lines and recessed storm drains.
      items.quad(
        pt(d, u, 0.01),
        pt(t, u, 0.01),
        pt(t, u, 0.133),
        pt(d, u, 0.133),
        0x898782,
      )
      strip(
        items,
        d,
        t,
        u,
        u + 0.2 * sign,
        0.133,
        part && (begin > 0 || end < e.length) ? 0xa44837 : 0xc5c0b4,
      )
      strip(walks, d, t, u + 0.2 * sign, u + 2.45 * sign, 0.12)
      strip(walks, d, t, u + 2.45 * sign, u + 5.9 * sign, 0.043)
      strip(items, d, t, u + 2.45 * sign, u + 2.5 * sign, 0.123, 0x868275)
      strip(items, d, t, u - 0.33 * sign, u - 0.025 * sign, 0.03, 0x88867f)
      if (!part && (Math.round(d / step) + seed) % 8 === 0) {
        for (let i = 0; i < 8; i++)
          strip(
            items,
            d + i * 0.07,
            d + i * 0.07 + 0.044,
            u - 0.315 * sign,
            u - 0.025 * sign,
            0.036,
            0x28292b,
          )
      }
      if (e.width >= 10.3) {
        const d1 = Math.max(d, begin + (throughStart ? 0 : 3.8)),
          d2 = Math.min(t, end - (throughEnd ? 0 : 3.8))
        strip(items, d1, d2, 0.08 * sign, 0.19 * sign, 0.039, 0xeeb039)
        if (w > 6)
          strip(
            items,
            d1,
            d2,
            u - 2.34 * sign,
            u - 2.43 * sign,
            0.038,
            edgeWhite,
          )
      }
    }
  }
  if (end - begin < 12) return
  for (const sign of [1, -1]) {
    if (sign === 1 ? throughStart : throughEnd) continue
    const start = sign > 0 ? begin : end
    const mark = (d, t, u, v, color) =>
      strip(
        items,
        sign > 0 ? start + d : start - t,
        sign > 0 ? start + t : start - d,
        sign * u,
        sign * v,
        0.044,
        color,
      )
    mark(3, 3.31, -w + 0.22, 0, cream)
    if (e.width > 9.9) {
      for (let i = -w + 0.49; i < w - 0.44; i += 0.94)
        mark(0.22, 2.36, i, i + 0.43, cream)
    } else {
      for (const d of [0.18, 2.35])
        mark(d, d + 0.14, -w + 0.14, w - 0.14, cream)
    }
    // Shallow ramps with yellow truncated domes at marked crossings.
    for (const side of [-1, 1]) {
      const u = sign * side * (w + 0.27)
      const d = start + sign * 1.18
      items.box(
        ...pt(d, u + side * sign * 0.32, 0.127),
        0.62,
        0.018,
        1.05,
        0xcb9b35,
        e.angle,
      )
    }
  }
}
function junction(n, road, walks, m) {
  const legs = n.edges.map((e) => {
    const sign = e.from === n ? 1 : -1
    return {
      dx: e.dx * sign,
      dz: e.dz * sign,
      w: e.width * 0.5,
      t: setback(n, e),
    }
  })
  if (n.gate) {
    const { a } = n.gate
    legs.push({ dx: -a.dx, dz: -a.dz, w: a.width / 2, t: 0 })
  }
  if (legs.length < 2) return
  legs.sort((a, b) => Math.atan2(a.dz, a.dx) - Math.atan2(b.dz, b.dx))
  const center = [n.x, n.y + skin, n.z]
  const cap = (leg, r, h = skin) => [
    n.x + leg.dx * leg.t - leg.dz * r,
    n.y + h,
    n.z + leg.dz * leg.t + leg.dx * r,
  ]
  const bilerp = (a, b, t, h) => [
    n.x + (a[0] - n.x) * (1 - t) + (b[0] - n.x) * t,
    n.y + h,
    n.z + (a[2] - n.z) * (1 - t) + (b[2] - n.z) * t,
  ]
  for (const [i, leg] of legs.entries()) {
    const next = legs[(i + 1) % legs.length]
    const l = cap(leg, -leg.w),
      r = cap(leg, leg.w),
      q = cap(next, -next.w)
    if (leg.t > 0) road.tri(center, r, l, 0xffffff)
    const cross = leg.dx * next.dz - leg.dz * next.dx
    if (legs.length === 2 && !leg.t && !next.t && cross >= 0) continue
    // Wedge between the two asphalt caps. Round its clipped corner.
    const gap = Math.hypot(q[0] - r[0], q[2] - r[2])
    if (gap < 0.12) continue
    const rounded = leg.t && next.t && cross > 0.56
    const curve = (t, off, h) => {
      const p = bilerp(cap(leg, leg.w + off), cap(next, -next.w - off), t, h)
      const f = rounded ? Math.min(0.85, gap * 0.13) * Math.sin(t * Math.PI) : 0
      p[0] -= (leg.dx + next.dx) * f
      p[2] -= (leg.dz + next.dz) * f
      return p
    }
    const steps = rounded ? 5 : 1
    for (let j = 0; j < steps; j++) {
      const u = j / steps,
        v = (j + 1) / steps
      const a = curve(u, 0, skin),
        b = curve(v, 0, skin)
      road.tri(center, b, a, 0xffffff)
      if (legs.length === 2 && gap < 0.2) continue
      const c = curve(u, 0, 0.121),
        d = curve(v, 0, 0.121)
      m.quad(a, b, d, c, 0xa59d93)
      walks.quad(c, d, curve(v, 2.45, 0.121), curve(u, 2.45, 0.121), 0xffffff)
    }
  }
}
// Cull by planar cell, never by nearest highway station alone. The player
// may be several city blocks from the portion of route currently on the HUD.
const cells = new Map()
for (const e of edges) {
  const x = Math.floor((e.from.x + e.to.x) / 396),
    z = Math.floor((e.from.z + e.to.z) / 396)
  const key = 'block:' + x + ':' + z
  if (!cells.has(key))
    cells.set(key, {
      key,
      x: x * 198 + 99,
      z: z * 198 + 99,
      edges: [],
      nodes: [],
      reach: 0,
    })
  const c = cells.get(key)
  c.edges.push(e)
  for (const n of [e.from, e.to]) {
    c.reach = Math.max(c.reach, Math.hypot(n.x - c.x, n.z - c.z))
    if (n.edges[0] === e) c.nodes.push(n)
  }
}
function makeCell(cell) {
  const g = new Group(),
    road = new StreetSurface(),
    walks = new StreetSurface(),
    items = new Batch()
  const vegetation = grove(g, rand(cell.x * 937 + cell.z))
  const solids = (g.userData.streetObstacles = [])
  for (const edge of cell.edges) paintEdge(edge, road, walks, items)
  for (const node of cell.nodes) junction(node, road, walks, items)
  plantStreets({
    edges: cell.edges,
    m: items,
    grove: vegetation,
    solids,
    lamp: (pos, e, base, heritage) => {
      const run = e.length - setback(e.from, e) - setback(e.to, e)
      fixture(
        g,
        pos,
        e.angle,
        !heritage,
        base,
        heritage ? 0.45 : 0.66,
        (e.to.y - e.from.y) / run,
      )
    },
    level: (x, z) => {
      const hit = blockAt(x, z, 38)
      return hit ? deckLevel(hit.edge, hit.d) : NaN
    },
    clear: (x, z, r) => {
      const hit = blockAt(x, z, 38)
      if (
        !hit ||
        hit.distance < hit.edge.width / 2 + r - 0.02 ||
        lotHit(x, z, r + 0.6, hit.s)
      )
        return false
      const p = project(x, z, hit.s, 540)
      return (
        p.d > 12 &&
        !(p.side < 0 && p.d + r > p.coast) &&
        !branchAt(p.s, x, z, r + 0.5)
      )
    },
  })
  vegetation.build()
  for (const batch of [road, walks, items]) {
    if (!batch.p.length) continue
    const { x, z } = cell
    for (let i = 0; i < batch.p.length; i += 3) {
      batch.p[i] -= x
      batch.p[i + 2] -= z
    }
    const mesh =
      batch === items
        ? items.mesh(g)
        : paving(batch, g, batch === road ? townAsphalt : sidewalk)
    mesh.position.set(x, 0, z)
  }
  g.name = cell.key
  return g
}
export function streamRoads(load, x, z, economy, obstacles) {
  obstacles.length = 0
  for (const cell of cells.values()) {
    if (
      Math.abs(cell.x - x) > cell.reach + 520 ||
      Math.hypot(cell.x - x, cell.z - z) > cell.reach + (economy ? 238 : 410)
    )
      continue
    const chunk = load(cell.key, () => makeCell(cell))
    if (Math.hypot(cell.x - x, cell.z - z) < cell.reach + 70)
      obstacles.push(...chunk.userData.streetObstacles)
  }
}
