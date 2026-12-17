import { elevation } from '../facades.js'
import { rand } from '../geometry.js'
import { storefront } from './shopfront.js'
import tenants from '../data/townTenants.json' with { type: 'json' }
import atlas from './shopfronts.json' with { type: 'json' }
import designs from './blockFaces.json' with { type: 'json' }

// Clockwise in the X,Z plane. An edge's left normal points out of the lot,
// so the sign reads left to right from the pavement on either side of town.
function outline(points) {
  const ring = points.filter(([x, z], i) => {
    const prev = points.at(i - 1)
    return prev[0] !== x || prev[1] !== z
  })
  let twice = 0
  for (let i = 0; i < ring.length; i++) {
    const [x, z] = ring[i],
      [a, b] = ring.at(i - 1)
    twice += a * z - b * x
  }
  if (!Number.isFinite(twice) || Math.abs(twice) < 0.01)
    throw Error('Invalid town building ring')
  if (twice > 0) ring.reverse()
  // A change in the vector file's first vertex must not shuffle room lights.
  const first = ring.reduce(
    (k, [x, z], i) =>
      x < ring[k][0] || (x === ring[k][0] && z < ring[k][1]) ? i : k,
    0,
  )
  return {
    ring: [...ring.slice(first), ...ring.slice(0, first)],
    area: Math.abs(twice) / 2,
  }
}
function seedFor(id) {
  let key = 2166136261
  for (const c of String(id)) key = Math.imul(key ^ c.charCodeAt(0), 16777619)
  return key >>> 0
}
const catalogue = [...atlas.tenants, ...atlas.reserved]
// Project POIs onto the facade tangent. Preserve their order on a long
// building, and leave unobserved shop bays with their inferred occupants.
function occupants(shops, face, hints, names, seed, accent) {
  const free = new Set(shops.units)
  const rows = hints.map(({ type, x, z }) => ({
    type,
    u: (x - face.x) * face.c + (z - face.z) * face.s,
  }))
  for (const { type, u } of rows.sort(
    (a, b) => a.u - b.u || a.type.localeCompare(b.type),
  )) {
    const candidates = names[type]
    if (!free.size || !candidates) continue
    const unit = [...free].sort(
      (a, b) => Math.abs(a.center - u) - Math.abs(b.center - u),
    )[0]
    const id = catalogue.findIndex(
      (r) =>
        r[1] ===
        (accent?.tag ?? candidates[(seed + free.size) % candidates.length]),
    )
    if (id < 0) throw Error('Unknown town tenant')
    const [trade, name, tag, bg, ink] = catalogue[id]
    Object.assign(unit, {
      id,
      type: trade,
      name,
      tag,
      bg,
      ink,
      awn: trade === 'retail',
      stripe: false,
      category: type,
    })
    free.delete(unit)
  }
}

// Select a roof from the survey outline, independently of detail distance.
// Keep the ridge well inside the footprint and retain a flat roof when
// opposite edges do not form a sufficiently regular rectangle.
function roofShape(ring, walls, area, finish, designs) {
  const { seed, family } = finish
  const data = designs.roofs?.[family]
  if (!data || ring.length !== 4 || area > 520) return
  const start = walls[0].w > walls[1].w ? 0 : 1
  const [a, b, c, d] = [0, 1, 2, 3].map((i) => walls[(start + i) % 4])
  if (
    b.w < 3 ||
    Math.abs(a.w - c.w) > 0.14 * a.w ||
    Math.abs(b.w - d.w) > 0.14 * b.w ||
    walls.some(
      (e, i) =>
        Math.abs(e.c * walls.at(i - 1).c + e.s * walls.at(i - 1).s) > 0.16,
    )
  )
    return
  const dice = rand(seed * 4903)
  const hip = dice() < data.hip
  if (!hip && (family === 'court' || family === 'sash')) return
  return {
    start,
    inset: hip ? Math.min(0.43, (0.44 * b.w) / a.w) : 0,
    rise: Math.min(2.61, b.w * data.slope * (0.44 + 0.11 * dice())),
    color: parseInt(
      data.tiles[Math.floor(dice() * data.tiles.length)].slice(1),
      16,
    ),
  }
}

export function planBlockFace({ lot, street, y = 0, style }, recipe = designs) {
  const { ring, area } = outline(lot.ring)
  const accent = recipe.frontages[lot.id]
  const hints = tenants.byId[lot.id] ?? []
  const profile = recipe.profiles[style?.alcove]
  const hash = seedFor(lot.id),
    dice = rand(hash)
  const dx = street.x - lot.x,
    dz = street.z - lot.z
  const distance = Math.hypot(dx, dz)
  const [nx, nz] = accent?.normal ?? [
    dx / (distance || 1),
    dz / (distance || 1),
  ]
  let face,
    best = -Infinity
  const walls = ring.map(([a, b], i) => {
    const [u, v] = ring[(i + 1) % ring.length]
    const w = Math.hypot(u - a, v - b)
    const c = (u - a) / w,
      s = (v - b) / w
    const x = (a + u) / 2,
      z = (b + v) / 2
    const toward = nz * c - nx * s
    const gap = distance - x * nx - z * nz
    const out = {
      x: lot.x + x,
      z: lot.z + z,
      y,
      w,
      c,
      s,
      i,
      side: -1,
      setback: accent
        ? Math.max(1.2, Math.min(32, (dx - x) * nx + (dz - z) * nz - 7.2))
        : gap - 7.2,
      retailReach: 36,
    }
    if (
      w >= 3.9 &&
      toward > 0.45 &&
      (accent || (dz - z) * c - (dx - x) * s > 0)
    ) {
      const score =
        toward * 11 +
        0.64 * Math.min(w, 17) -
        0.52 * gap -
        0.12 * Math.abs(x * nz - z * nx)
      if (score > best) {
        face = out
        best = score
      }
    }
    return out
  })
  const families = style?.families ?? ['court']
  let family = families[Math.floor(dice() * families.length)]
  const trade =
    accent?.trade ??
    (hints.length && face?.w >= 5.5
      ? 'retail'
      : dice() < (style?.trade ?? 0) &&
          area > 46 &&
          face?.w >= 5.5 &&
          face.w <= 46 &&
          face.setback < 33 &&
          face.setback >= 1.15
        ? dice() < style.studio
          ? 'studio'
          : 'retail'
        : null)
  const roll = dice()
  const motif =
    accent?.finish ??
    (trade && profile && face.w >= 8
      ? roll < profile.deco
        ? 'deco'
        : roll < profile.deco + profile.brick
          ? 'brick'
          : null
      : null)
  if (motif) family = 'court'
  const finish = elevation(hash >>> 16, hash & 65535, { family })
  if (motif === 'cornice')
    Object.assign(finish, { wall: 0xeee6d6, cap: 0xcfc1ac, pitch: 3.32 })
  if (motif === 'deco')
    Object.assign(finish, { wall: 0xeee8d7, cap: 0xb5a483, pitch: 2.32 })
  if (motif === 'brick')
    Object.assign(finish, { wall: 0x9e624a, cap: 0xc2aa8e, pitch: 2.68 })
  const randomUpper = dice() < (style?.upper ?? 0.24)
  const inferred = trade
    ? 4.26 + (randomUpper ? 3.24 : 0)
    : 3.38 + (randomUpper ? 3.05 : 0)
  const top =
    accent?.height ??
    (lot.height > 0 && Number.isFinite(lot.height) ? lot.height : inferred)
  const levels = Math.min(18, Math.max(1, Math.round(top / 3.37)))
  const shops =
    trade && face && top >= 3.4
      ? storefront(face, trade, finish.seed, top)
      : null
  if (shops && motif && top > 5.1) {
    shops.level = Math.max(3.42, Math.min(3.96, top * 0.61))
    shops.upper = Math.max(1, Math.round((top - shops.level) / 3.1))
  }
  if (shops && hints.length)
    occupants(shops, face, hints, recipe.tenants, finish.seed, accent)
  const roof =
    !trade && levels < 3
      ? roofShape(ring, walls, area, finish, recipe)
      : undefined
  return { face, walls, ring, finish, top, levels, shops, motif, accent, roof }
}
