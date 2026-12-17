// Positions are in the street frame. U runs along the surveyed edge,
// V starts at the curb and points toward the private frontage.
import { rand } from '../geometry.js'
import { planHouseFront } from './houseFront.js'
import { planBlockFace } from './blockFaces.js'
import { roadDistricts } from './roadFronts.js'
import { blockAt, deckLevel } from '../blockGraph.js'
import { lotHit } from '../townBlocks.js'
import { branchAt } from '../townNetwork.js'
import { project } from '../drivePath.js'
import book from '../data/roadbook.json' with { type: 'json' }

const district = roadDistricts(book.markers)
const schemes = {
  bay: { tree: 0, shade: 0.64, flower: 0xa385dd, mulch: 0x53443b },
  deck: { tree: 1, shade: 0.44, flower: 0xd54477, mulch: 0x665444 },
  court: { tree: 0, shade: 0.62, flower: 0xe88142, mulch: 0x584238 },
  marquee: { tree: 3, shade: 0.63, flower: 0xb468cf, mulch: 0x73533d },
  arcade: { tree: 2, shade: 0.42, flower: 0xe9ab38, mulch: 0x685342 },
}

export function gardenPoint({ edge, side }, u, v, h = 0) {
  const t = side * (edge.width * 0.5 + v)
  return [
    edge.from.x + u * edge.dx - t * edge.dz,
    deckLevel(edge, u) + h,
    edge.from.z + u * edge.dz + t * edge.dx,
  ]
}

export function gardenFront(
  lot,
  edge,
  style,
  clear,
  scheme = schemes[style?.alcove] ?? schemes.court,
) {
  const plan = planBlockFace({ lot, street: lot.street, style })
  const { face, shops, finish } = plan
  if (!face) return
  const projectU = (x, z) =>
    (x - edge.from.x) * edge.dx + (z - edge.from.z) * edge.dz
  const side = Math.sign(
    (face.z - edge.from.z) * edge.dx - (face.x - edge.from.x) * edge.dz,
  )
  const a = face.c * edge.dx + face.s * edge.dz
  if (-a * side < 0.94) return
  const c = projectU(face.x, face.z)
  const b =
    ((face.z - edge.from.z) * edge.dx - (face.x - edge.from.x) * edge.dz) *
      side -
    edge.width * 0.5
  const slope = (side * (face.s * edge.dx - face.c * edge.dz)) / a
  const depth = (u) => b + (u - c) * slope
  if (b < 4 || b > 24) return
  const left = Math.max(14, c - Math.abs(a) * face.w * 0.5 + 0.36)
  const right = Math.min(
    edge.length - 14,
    c + Math.abs(a) * face.w * 0.5 - 0.36,
  )
  if (right - left < 2.5) return
  const frame = {
    id: lot.id,
    edge,
    side,
    scheme,
    seed: finish.seed,
    left,
    right,
    depth,
    walks: [],
    beds: [],
  }
  const point = (u, v) => gardenPoint(frame, u, v)
  const empty = (u, v, r) => {
    const [x, , z] = point(u, v)
    return clear(x, z, r, edge, lot)
  }
  // Reuse the door axes of shopfront() and the first residential bay.
  const porch = planHouseFront({
    lot,
    plan,
    style,
    routeDistance: project(lot.x, lot.z, lot.s, 550).d,
  })
  const setback = porch ? 1.84 : 1.34
  const jambs = porch
    ? [porch.door]
    : shops
      ? shops.units.map((t) => t.center - 0.5 * t.size + 1.57)
      : [
          -face.w * 0.5 +
            (0.5 * face.w) / Math.max(1, Math.round(face.w / finish.pitch)),
        ]
  const doors = jambs.map((u) => c + u * a).sort((a, b) => a - b)
  const random = rand(finish.seed)
  let next = left
  for (const door of [...doors, right + setback]) {
    const end = Math.min(right, door - setback)
    if (end - next >= 2.48) {
      const w = Math.min(end - next, 5.3 + random() * 5.7)
      const l = next + random() * (end - next - w),
        r = l + w
      const start = 3.5 + random() * 0.35
      let back = Math.min(depth(l), depth(r), 12) - 0.56
      back = Math.min(back, start + 2.3 + random() * 4.15)
      let ok = back - start >= 1.16
      for (let i = 0; ok && i <= Math.ceil(w / 1.5); i++) {
        const u = l + (i * w) / Math.ceil(w / 1.5)
        for (let v = start; v <= back + 0.79; v += 0.8) {
          if (!empty(u, Math.min(v, back), 0.56)) {
            ok = false
            break
          }
        }
      }
      if (ok) {
        const seed = Math.floor(random() * 4294967296)
        const tree =
          w > 3.65 &&
          back - start > 2.05 &&
          random() < scheme.shade &&
          empty(
            l + w * (seed % 2 === 0 ? 0.32 : 0.68),
            start + (back - start) * 0.54,
            3.05,
          )
        frame.beds.push({ l, r, start, back, seed, tree })
      }
    }
    next = Math.max(next, door + setback)
  }
  for (const door of doors) {
    if (
      door < left + 0.72 ||
      door > right - 0.72 ||
      depth(door) > 12 ||
      depth(door) < 3.72
    )
      continue
    let ok = true
    for (let v = 2.52; ok && v < depth(door) - 1; v += 0.5)
      ok = empty(door, v, 0.79)
    if (ok) frame.walks.push(door)
  }
  if (frame.beds.length || frame.walks.length) return frame
}
function clear(x, z, r, edge, lot) {
  if (lotHit(x, z, r, lot.s)) return false
  const p = blockAt(x, z, 15)
  if (p?.edge !== edge || branchAt(p.s, x, z, r + 3.2)) return false
  const q = project(x, z, p.s, 550)
  return q.d >= 14 + r && (q.side > 0 || q.coast > q.d + r + 3)
}

// Large gaps which have no surveyed building for the first 13 m may
// soften a long blank apron. Leave a full driveway between each pair.
function treeBays(edge, lots, claimed, exclude) {
  const output = []
  const n = Math.floor((edge.length - 15) / 24)
  for (const side of [-1, 1]) {
    const occupied = claimed[side === 1 ? 1 : 0]
    for (let i = 0; i < n; i++) {
      const u = 13 + ((edge.length - 26) * (i + 0.5)) / n
      const [x, , z] = gardenPoint({ edge, side }, u, 5)
      let nearest,
        distance = 55
      for (const lot of lots) {
        const d = Math.hypot(lot.x - x, lot.z - z)
        if (d < distance) {
          distance = d
          nearest = lot
        }
      }
      if (!nearest || exclude.has(nearest.id)) continue
      const span = book.spans.findLast((row) => row[0] <= nearest.s)
      const scheme =
        schemes[district(nearest.s, span?.[3], 0.5)?.alcove] ?? schemes.court
      const seed =
        (Math.imul(Math.floor(edge.length * 100), 13) +
          Math.imul(i + 3 * side, 853)) >>>
        0
      const w = 2.64 + rand(seed)() * 1.45
      const frame = {
        edge,
        side,
        scheme,
        seed,
        left: u - w,
        right: u + w,
        walks: [],
        id: nearest.id,
      }
      if (occupied.some((q) => q.left < u + w + 2 && q.right > u - w - 2))
        continue
      let ok = true
      for (let j = -w; j <= w + 1.4 && ok; j += 1.4) {
        for (let v = 3.58; v < 13.5 && ok; v += 1.24) {
          const [x, , z] = gardenPoint(frame, u + Math.min(j, w), v)
          ok = clear(x, z, 0.91, edge, nearest)
        }
      }
      if (!ok) continue
      frame.beds = [
        { l: u - w, r: u + w, start: 3.58, back: 7.83, seed, tree: true },
      ]
      output.push([nearest, frame])
    }
  }
  return output
}

// Keep door, bed and drive clearances consistent across streaming cells.
// Group candidates by edge, and give the nearest frontage first claim.
export function gardenIndex(lots, exclude = new Set()) {
  const eligible = new Map(),
    cache = new Map(),
    owners = new Map()
  for (const lot of lots) {
    if (lot.street.deck == null || lot.gap > 31) continue
    const e = blockAt(lot.street.x, lot.street.z, 2)?.edge
    if (!e) continue
    if (!eligible.has(e)) eligible.set(e, [])
    eligible.get(e).push(lot)
    owners.set(lot, e)
  }
  return (lot) => {
    const edge = owners.get(lot)
    if (!edge) return []
    if (!cache.has(edge)) {
      const byLot = new Map(),
        claimed = [[], []]
      for (const b of eligible
        .get(edge)
        .sort((a, b) => a.gap - b.gap || a.id.localeCompare(b.id))) {
        const span = book.spans.findLast((row) => row[0] <= b.s)
        const style = district(b.s, span?.[3], 0.5)
        const frame = gardenFront(
          b,
          edge,
          style,
          clear,
          style?.alcove === 'deck' && style.families.includes('tile')
            ? schemes.court
            : undefined,
        )
        if (!frame) continue
        const side = claimed[frame.side === 1 ? 1 : 0]
        if (side.some((q) => q.left < frame.right && frame.left < q.right))
          continue
        side.push(frame)
        if (!exclude.has(b.id)) byLot.set(b, [frame])
      }
      for (const [owner, frame] of treeBays(
        edge,
        eligible.get(edge),
        claimed,
        exclude,
      )) {
        if (!byLot.has(owner)) byLot.set(owner, [])
        byLot.get(owner).push(frame)
      }
      cache.set(edge, byLot)
    }
    return cache.get(edge).get(lot) ?? []
  }
}
