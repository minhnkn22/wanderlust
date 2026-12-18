// Planting is inferred from the frontage district. An importer may supply
// its own profile(edge) without changing the graph or the placement pass.
import book from './data/roadbook.json' with { type: 'json' }
import { roadDistricts } from './builder/roadFronts.js'
import { palmForm } from './canopyRecipe.js'
import { rand } from './geometry.js'
import { treeSize } from './builder/trees.js'

const district = roadDistricts(book.markers)
const palettes = {
  marquee: { palm: 0.29, tree: 0, flower: 0xef7756, mast: 0x687374 },
  court: { palm: 0.055, tree: 0, flower: 0xb792cf, mast: 0x405854 },
  deck: { palm: 0.26, tree: 1, flower: 0xdb477e, mast: 0x2e5050 },
  arcade: {
    palm: 0.07,
    tree: 2,
    flower: 0xffb93d,
    mast: 0x31453b,
    heritage: true,
  },
  bay: { palm: 0, tree: 0, flower: 0xb897cf, mast: 0x485459 },
}
function profileFor(edge) {
  const s = (edge.from.s + edge.to.s) / 2
  const style = district(s, book.spans.findLast((row) => row[0] <= s)?.[3], 0.5)
  if (style?.alcove === 'deck' && style.families.includes('tile'))
    return palettes.court
  return palettes[style?.alcove] ?? palettes.bay
}
function seed(id) {
  let n = 2166136261
  for (const c of String(id)) n = Math.imul(n ^ c.charCodeAt(0), 16777619)
  return n
}

// Trim back from actual junctions. Carry the exclusion across short survey
// fragments and keep a smaller margin either side of a gentle bend.
function margin(e, node) {
  let distance = 0
  while (distance < 11 && !node.gate && node.edges.length === 2) {
    const next = node.edges[0] === e ? node.edges[1] : node.edges[0]
    const dot =
      (next.dx * e.dx + next.dz * e.dz) *
      (next.from === node ? 1 : -1) *
      (e.to === node ? 1 : -1)
    if (dot < 0.96 || next.width !== e.width || !(next.length > 0)) break
    distance += next.length
    node = next.from === node ? next.to : next.from
    e = next
  }
  return Math.max(3, 14 - distance)
}

// Each edge has a private stream so streaming a neighbouring block cannot
// reshuffle this one. Keep fixtures in the outer metre of the 2.45 m walk.
export function streetPlanting(edges, clear, profile = profileFor) {
  const sites = []
  // Stable emission order keeps the grove's per-tree shade and yaw
  // independent of the order in which source records were downloaded.
  const ordered = [...edges].sort((a, b) =>
    String(a.id) < String(b.id) ? -1 : String(a.id) > String(b.id) ? 1 : 0,
  )
  for (const e of ordered) {
    const start = margin(e, e.from)
    const run = e.length - start - margin(e, e.to)
    if (!(run > 0)) continue
    const r = rand(seed(e.id))
    const count = 1 + Math.floor(run / 17)
    if (run < 8 && r() > 0.45) continue
    const phase = Math.floor(r() * 3)
    const side0 = r() < 0.5 ? -1 : 1
    const palette = profile(e)
    const species = rand(seed(e.name || e.id))() < 0.8 ? palette.tree : 0
    for (let i = 0; i < count; i++) {
      const base = start + run * ((i + 0.5) / count)
      const side = i % 2 ? side0 : -side0
      for (const k of [side, -side]) {
        const d = base + (r() - 0.5) * Math.min(5, run * 0.8)
        const place = (kind, offset, reach, radius, h = 0, type = 0) => {
          const u = k * (e.width / 2 + offset)
          const x = e.from.x + d * e.dx - u * e.dz,
            z = e.from.z + d * e.dz + u * e.dx
          const key = Math.floor(r() * 4294967296)
          // Check both ends of the long flower box or tree grate, too.
          const well = kind === 'bed' || kind === 'palm' || kind === 'tree'
          if (
            clear(x, z, reach) &&
            (!well ||
              [-0.55, 0.55].every((t) =>
                clear(x + t * e.dx, z + t * e.dz, 0.4),
              ))
          )
            sites.push({ e, k, x, z, key, palette, kind, radius, h, type })
        }
        if (k === side && (i + phase) % 3 === 0) place('light', 0.56, 0.3, 0.14)
        else {
          const t = r()
          if (t < 0.075) place('hydrant', 0.56, 0.33, 0.2)
          else if (t < 0.22) place('bed', 0.58, 0.4, 0.35)
          else if (t < 0.68) {
            if (r() < palette.palm)
              place('palm', 0.59, 0.4, 0.23, 8.25 + r() * 4)
            else place('tree', 0.59, 0.4, 0.21, 4.9 + r() * 2.2, species)
          } else if (t < 0.792 && run > 7) {
            // Soft garden edge beyond the walking lane, with a generous
            // buffer for windows, projecting steps and other sidewalks.
            place('garden', 4.1, 1.64, 0, 0.74 + r() * 0.66, 4)
          }
        }
      }
    }
  }
  return sites
}

// A small folded silhouette from the same crown specification as the coast.
function palm(m, p, h, r) {
  const { dx, dz, fronds, girth } = palmForm(h, r)
  const u = dx * 0.33,
    v = dz * 0.33
  const tip = p(u, h, v)
  m.pole(p(0, -0.08), tip, girth * 1.2, girth * 0.78, 0x816048, 6)
  m.pole(p(u, h - 1, v), tip, 0.2, 0.42, 0x665032, 6)
  for (let i = 0; i < fronds.length; i += 2) {
    const f = fronds[i]
    const a = Math.cos(f.yaw),
      b = Math.sin(f.yaw)
    const leaf = (t, w, bend) =>
      p(
        u + t * f.reach * a - w * b,
        h + t * f.rise + bend,
        v + t * f.reach * b + w * a,
      )
    const end = leaf(1, 0, 0),
      spine = leaf(0.53, 0, f.fold)
    for (const k of [-1, 1]) {
      const mid = leaf(0.53, k * f.span * 0.54, f.fold * 0.56)
      const color = f.dry ? 0x82613c : k === 1 ? 0x627331 : 0x3a592b
      m.tri(tip, mid, spine, color)
      m.tri(spine, mid, end, color)
    }
  }
}

function lantern(m, p, style) {
  const c = style.mast
  const height = style.heritage ? 4.1 : 6.7
  m.pole(p(0, -0.08), p(0, 0.41), 0.16, 0.11, c, 6)
  m.pole(p(0, 0.41), p(0, height), 0.104, 0.056, c, 6)
  if (style.heritage) {
    m.pole(p(0, 0.39), p(0, 0.5), 0.143, 0.112, c, 6)
    m.pole(p(0, height - 0.19), p(0, height - 0.09), 0.089, 0.117, c, 6)
    m.pole(p(0, height), p(0, height + 0.12), 0.08, 0.21, c, 6)
    m.pole(p(0, height + 0.12), p(0, height + 0.62), 0.21, 0.28, 0xffebc3, 6)
    m.pole(p(0, height + 0.62), p(0, height + 0.84), 0.34, 0.009, c, 6)
  } else {
    m.pole(p(0, height), p(0, 7.33, -1.24), 0.065, 0.044, c, 5)
    m.pole(p(0, 7.33, -1.24), p(0, 7.37, -2.03), 0.045, 0.062, c, 5)
    m.pole(p(0, 7.31, -1.82), p(0, 7.43, -1.82), 0.283, 0.141, 0x626767, 6)
    m.pole(p(0, 7.24, -1.82), p(0, 7.31, -1.82), 0.02, 0.251, 0xf5edd4, 6)
  }
}

function hydrant(m, p) {
  const paint = 0xdfa934
  m.pole(p(0, -0.08), p(0, 0.69), 0.136, 0.116, paint, 7)
  m.pole(p(0, 0.69), p(0, 0.79), 0.15, 0.066, 0xb8412d, 7)
  m.pole(p(-0.207, 0.52), p(0.207, 0.52), 0.077, 0.077, paint, 6)
  m.pole(p(0, 0.38), p(0, 0.38, -0.19), 0.106, 0.094, paint, 6)
  for (const k of [-1, 1])
    m.pole(p(0.2 * k, 0.52), p(0.246 * k, 0.52), 0.081, 0.014, 0x544b40, 5)
}

function blooms(m, p, tone, r) {
  // Two clumps of curled leaves catching the sun, with upright flower spikes.
  for (const x of [-0.29, 0.29]) {
    const root = p(x, 0.14)
    for (let j = 0; j < 9; j++) {
      const t = j * 2.4,
        u = Math.cos(t),
        v = Math.sin(t)
      const a = x + u * 0.18,
        b = v * 0.18,
        h = 0.33 + r() * 0.19
      m.tri(
        root,
        p(a - 0.052 * v, h, b + 0.052 * u),
        p(a + 0.052 * v, h, b - 0.052 * u),
        0x527143,
      )
      m.tri(
        p(a - 0.052 * v, h, b + 0.052 * u),
        p(a + 0.052 * v, h, b - 0.052 * u),
        p(x + 0.28 * u, h - 0.105, 0.28 * v),
        0x859552,
      )
      if (j % 2 === 0)
        m.tri(
          p(a - 0.054, h - 0.05, b),
          p(a + 0.06, h - 0.05, b),
          p(a, h + 0.14, b + 0.06),
          tone,
        )
    }
  }
}

export function plantStreets({
  edges,
  m,
  grove,
  level,
  clear,
  solids,
  lamp,
  profile,
}) {
  const sites = streetPlanting(edges, clear, profile)
  for (const { e, k, x, z, key, palette, kind, radius, h, type } of sites) {
    const base = level(x, z)
    if (!Number.isFinite(base)) continue
    const y = base + 0.12
    if (kind === 'bed') {
      for (const d of [-0.32, 0.32])
        solids.push({ x: x + d * e.dx, z: z + d * e.dz, radius })
    } else if (radius)
      // A baked species brings its own stem; plates keep the nominal post.
      solids.push({ x, z, radius: treeSize(type, h)?.stem ?? radius })
    const p = (u, v, w = 0) => [
      x + e.dx * u - k * e.dz * w,
      y + v,
      z + e.dz * u + k * e.dx * w,
    ]
    const r = rand(key)
    if (kind === 'garden') {
      for (const i of [-0.5, 0.5]) {
        const [a, , b] = p(i * 0.84, 0, r() * 0.43 - 0.215)
        grove.at(
          a,
          (level(a, b) ?? base) - 0.09,
          b,
          h * (0.77 + r() * 0.36),
          0.83 + 0.24 * r(),
          type,
        )
      }
    } else if (kind === 'light') {
      lantern(m, p, palette)
      const pos = palette.heritage ? p(0, 4.53) : p(0, 7.32, -1.82)
      lamp?.(pos, e, base, palette.heritage)
    } else if (kind === 'hydrant') hydrant(m, p)
    else {
      const bed = kind === 'bed'
      const rise = bed ? 0.18 : 0.034
      const soil = (u, v) => {
        const [a, , b] = p(u, 0, v)
        return [a, (level(a, b) ?? base) + 0.12 + (bed ? 0.195 : 0.034), b]
      }
      const corners = [
        soil(-0.66, -0.38),
        soil(0.66, -0.38),
        soil(0.66, 0.38),
        soil(-0.66, 0.38),
      ]
      m.quad(...corners, 0x54483b)
      for (let i = 0; i < 4; i++) {
        const a = corners.at(i - 1),
          b = corners[i]
        const bottom = ([x, y, z]) => [x, y - rise - 0.061, z]
        m.quad(a, b, bottom(b), bottom(a), bed ? 0xb7aa93 : 0x504940)
      }
      if (bed) blooms(m, p, palette.flower, r)
      else if (kind === 'palm') palm(m, p, h, r)
      else grove.at(x, y - 0.16, z, h, 0.88 + 0.22 * r(), type)
    }
  }
}
