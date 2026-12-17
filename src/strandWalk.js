import { waterfronts, waterfrontShore } from './waterfronts.js'
import { localAt, worldAt } from './boarding.js'
import { planStrand, datum } from './builder/strand.js'
import { wharfWidth } from './builder/wharf.js'
import { walkPath } from './footGuide.js'
import { ramp, swellAt } from './swell.js'

const plans = new WeakMap()
export function strandLayout(site) {
  if (!site.beach) return
  if (!plans.has(site)) plans.set(site, planStrand(site))
  return plans.get(site)
}
export const strandGates = (site) => strandLayout(site)?.gates.slice() ?? []
export const beaches = waterfronts
  .filter((site) => site.beach)
  .map(strandLayout)

export function shoreFor(x, z, extra = 0) {
  for (const b of beaches) {
    if (
      Math.abs(x - b.center.x) > b.bounds + extra ||
      Math.abs(z - b.center.z) > b.bounds + extra
    )
      continue
    const [u, v] = localAt(b.frame, { x, z })
    if (
      u >= b.left - 65 - extra &&
      u <= b.right + 65 + extra &&
      v > b.water - 141 - extra &&
      v < b.water + 335 + extra
    )
      return b
  }
}
const estuaries = beaches.filter((b) => b.site.beach.inland)
export function strandInland(x, z) {
  for (const b of estuaries) {
    const land = b.inland(x, z)
    if (land) return land
  }
}
export function strandSurface(x, z) {
  const b = shoreFor(x, z)
  if (b) {
    const [u, v] = localAt(b.frame, { x, z })
    const inland = localAt(b.site.street, { x, z })[1] - b.site.plaza[3]
    if (inland >= -19) {
      const water = v - b.shore(u)
      const weight =
        ramp(-65, -7, Math.min(u - b.left, b.right - u)) *
        ramp(-19, -7, inland) *
        (1 - ramp(188, 222, water))
      if (weight > 0) {
        let base = b.base(u, v)
        // Blend into the existing terrace or deep shelf, never the
        // unmodified DEM between two overlapping shoreline recipes.
        if (weight < 1) {
          const old = waterfrontShore(x, z)
          if (old?.sand || old?.grade) {
            const extra = old.weight * (1 - weight)
            const total = weight + extra
            base = (base * weight + old.base * extra) / total
            return { base, water, weight: total, sand: true, beach: true }
          }
        }
        return { base, water, weight, sand: true, beach: true }
      }
    }
  }
  return waterfrontShore(x, z)
}

// Resolve from the actor first, then probe the proposed movement. A deck
// and a walk below it occupy the same horizontal point. Only commit the
// lower layer after actual movement, never from a foot or camera probe.
export function strandAt(p, x = p.x, z = p.z) {
  const b = shoreFor(x, z)
  if (!b) return
  const { site } = b
  const [u, v] = localAt(site.street, { x, z })
  const d = v - site.plaza[3]
  if (d < -1) return
  for (const g of b.gates) {
    const lateral = Math.abs(u - g.x)
    if (
      (d >= -0.39 || p.strand === site.id) &&
      d <= g.depth + 0.52 &&
      lateral < g.width / 2 + 0.12
    ) {
      return {
        site,
        b,
        sand: false,
        gate: g,
        d,
        offset: -90,
        height: g.rise(d),
        pass: (r) => lateral < g.width / 2 - r - 0.12,
      }
    }
  }
  const [a, c] = localAt(b.frame, { x, z }),
    offset = c - b.shore(a)
  if (p.strand !== site.id) {
    if (
      d < 0 ||
      a < b.left ||
      a > b.right ||
      offset > 48 ||
      c < Math.min(b.water, b.shore(a)) - 100
    )
      return
    if (site.at(p)) return
  }
  const [cross, along] = localAt(site.deck, { x, z })
  const under =
    along > -0.35 &&
    along < site.spec.length &&
    Math.abs(cross) < wharfWidth(site.spec, Math.max(0, along)) * 0.5 + 4
  return { site, b, sand: true, offset, under, pass: (r) => b.free(a, c, r) }
}
export function strandSync(p) {
  const hit = strandAt(p)
  if (hit?.sand || hit?.d > 0) p.strand = hit.site.id
  else if (p.strand) delete p.strand
}
export function strandState(hit, p, area, time, wind) {
  if (!hit.sand) return null
  const { offset } = hit
  const wave = swellAt(p.x, p.z, offset, time, wind)
  const floor = area.height(p.x, p.z),
    surface = datum + area.group.position.y + wave.height
  return {
    offset,
    floor,
    surface,
    depth: surface - floor,
    phase: wave.phase,
    swim: offset > 3.3,
    height: area.height,
    press: area.press,
  }
}

// The existing foot planner handles gaps between piles. Long beaches
// need several local passes, with exact goals at both ends of the ramp.
function link(path, p, goal, pass) {
  let from = p
  for (let i = 0; i < 36; i++) {
    const n = Math.ceil(Math.hypot(goal.x - from.x, goal.z - from.z) / 0.24)
    let clear = true
    for (let j = 1; clear && j <= n; j++)
      clear = pass(
        from.x + ((goal.x - from.x) * j) / n,
        from.z + ((goal.z - from.z) * j) / n,
      )
    if (clear) {
      path.push(goal)
      return true
    }
    const leg = walkPath(from, goal, pass)
    if (!leg.length) return false
    path.push(...leg.map(({ x, z }) => ({ x, z })))
    const end = path.at(-1)
    if (Math.hypot(end.x - goal.x, end.z - goal.z) < 0.45) {
      path[path.length - 1] = goal
      return true
    }
    if (Math.hypot(end.x - from.x, end.z - from.z) < 0.12) return false
    from = end
  }
  return false
}
export function strandRoute(hit, p) {
  const { site, b } = hit
  const distance = (a, q) => Math.hypot(a.x - q.x, a.z - q.z)
  const g =
    hit.gate ??
    b.gates.reduce((a, c) => (distance(a.toe, p) < distance(c.toe, p) ? a : c))
  const path = []
  const entry = (v) => worldAt(site.street, g.x, g.z + v)
  if (hit.sand) {
    const pass = (x, z) => b.free(...localAt(b.frame, { x, z }), 0.39)
    link(path, p, entry(g.depth + 1.66), pass)
  }
  path.push(entry(-1.3))
  const lanes =
    site.parkPath ??
    site.walk.filter((q) => {
      const v = localAt(site.street, q)[1]
      return v > site.plaza[1] && v < site.plaza[3]
    })
  const target = lanes.reduce((a, c) =>
    distance(a, entry(-2)) < distance(c, entry(-2)) ? a : c,
  )
  link(path, path.at(-1), target, (x, z) => site.at({ x, z })?.pass(0.32))
  return path.concat(site.route(target, true))
}

export function strandOut(site, p) {
  const b = strandLayout(site)
  if (!b) return []
  const distance = (a) => Math.hypot(p.x - a.toe.x, p.z - a.toe.z)
  const g = b.gates.reduce((a, c) => (distance(a) < distance(c) ? a : c))
  const path = []
  const entry = (v) => worldAt(site.street, g.x, g.z + v)
  const walk = (x, z) => site.at({ x, z })?.pass(0.32)
  const [u, v] = localAt(site.street, p)
  if (site.parkPath) {
    const lane = site.boardwalk.path[0][1]
    if (u > 20 && v > site.plaza[1] && v < site.plaza[3]) {
      if (Math.abs(u - g.x) > 4) link(path, p, site.point(u, lane), walk)
    } else {
      const hub = site.walk.find(
        (q) => Math.abs(localAt(site.street, q)[1] - lane) < 0.1,
      )
      const way = site.route(p, false)
      const route = way.includes(hub) ? way : site.route(p, true)
      if (route.includes(hub))
        path.push(...route.slice(0, route.indexOf(hub) + 1))
    }
    if (Math.abs(u - g.x) > 4)
      link(path, path.at(-1) ?? p, site.point(g.x, lane), walk)
  }
  link(path, path.at(-1) ?? p, entry(-1.7), walk)
  const end = entry(g.depth + 1.7)
  // Commit the lower layer before the local planner probes past the
  // ramp. Otherwise a short ramp can make sand look like a pier edge.
  path.push(entry(g.depth * 0.5), end)
  const pass = (x, z) => b.free(...localAt(b.frame, { x, z }), 0.39)
  const dest = b.point(g.a, b.shore(g.a) - 5)
  link(path, end, dest, pass)
  return path
}
