// Gameplay, traffic and the renderer share one world-space street graph.
// X east, Z south, bearings in the same frame as the highway and gates.
import pack from './data/blockNetwork.json' with { type: 'json' }
import { townNodes } from './townNetwork.js'
import { ridge } from './highland.js'
import { project } from './drivePath.js'

// Pad insertions so narrow queries touch only one bucket. This also indexes
// buildings by their world bounds around bends in the original route.
export function localIndex(items, bounds, pad = 0, size = 56) {
  const cells = new Map(),
    none = []
  const key = (i, j) => i * 1000003 + j
  for (const item of items) {
    const [l, t, r, b] = bounds(item)
    for (
      let i = Math.floor((l - pad) / size);
      i <= Math.floor((r + pad) / size);
      i++
    )
      for (
        let j = Math.floor((t - pad) / size);
        j <= Math.floor((b + pad) / size);
        j++
      ) {
        const k = key(i, j)
        if (!cells.has(k)) cells.set(k, [])
        cells.get(k).push(item)
      }
  }
  return (x, z) =>
    cells.get(key(Math.floor(x / size), Math.floor(z / size))) || none
}
export function compileBlocks(data, ties, level = () => 0) {
  if (data.version !== 1) throw Error('Unsupported block network')
  const byId = new Map(),
    ids = new Set(),
    cross = new Map(ties.map((n) => [n.id, n]))
  const nodes = data.nodes.map((item) => {
    const { id, x, z, s, crossing, arm } = item
    if (id == null || byId.has(id) || ![x, z, s].every(Number.isFinite))
      throw Error('Invalid street node ' + id)
    const node = { ...item, edges: [] }
    if (crossing != null) {
      const n = cross.get(crossing),
        a = n?.arms[arm]
      if (
        !a ||
        Math.hypot(n.x + a.dx * a.length - x, n.z + a.dz * a.length - z) > 0.45
      )
        throw Error('Detached street ' + id)
      node.gate = { n, a }
    }
    node.y = level(node)
    byId.set(id, node)
    return node
  })
  const edges = data.edges.map((e) => {
    const from = byId.get(e.from),
      to = byId.get(e.to)
    if (
      !from ||
      !to ||
      e.id == null ||
      ids.has(e.id) ||
      typeof e.name !== 'string' ||
      !(e.width > 0 && e.width <= 25)
    )
      throw Error('Invalid street edge ' + e.id)
    ids.add(e.id)
    const x = to.x - from.x,
      z = to.z - from.z,
      length = Math.hypot(x, z)
    if (length < 0.1) throw Error('Collapsed block edge ' + e.id)
    const dx = x / length,
      dz = z / length,
      angle = Math.atan2(-dx, -dz)
    const edge = { ...e, from, to, dx, dz, angle, length }
    from.edges.push(edge)
    to.edges.push(edge)
    return edge
  })
  const nearby = localIndex(
    edges,
    ({ from: a, to: b }) => [
      Math.min(a.x, b.x),
      Math.min(a.z, b.z),
      Math.max(a.x, b.x),
      Math.max(a.z, b.z),
    ],
    56,
    54,
  )
  const blockAt = (x, z, margin = 0) => {
    let best
    for (const edge of nearby(x, z)) {
      const { from, dx, dz, length, width } = edge
      const r = width / 2 + margin
      if (r <= 0) continue
      const tx = x - from.x,
        tz = z - from.z
      const u = tz * dx - tx * dz
      if (Math.abs(u) > r) continue
      const along = tx * dx + tz * dz,
        d = Math.max(0, Math.min(length, along))
      const square = u * u + (d - along) ** 2
      if (square > r * r || (best && square > best.distance ** 2)) continue
      const distance = Math.sqrt(square)
      best = {
        edge,
        d,
        u,
        distance,
        s: from.s + (edge.to.s - from.s) * (d / length),
      }
    }
    return best
  }
  return { edges, nodes, blockAt, nearby }
}
export const { edges, nodes, blockAt, nearby } = compileBlocks(
  pack,
  townNodes,
  (node) => {
    const ref = node.gate?.n
    return ridge.height(ref ? project(node.x, node.z, ref.s, 115).s : node.s)
  },
)
// Hold the deck level at branching nodes so streets with different grades
// share one junction surface, then interpolate on the open straight.
export function setback(node, edge) {
  const arms = node.edges.length + (node.gate ? 1 : 0)
  if (arms < 3) {
    if (node.gate || arms < 2) return 0
    const [a, b] = node.edges
    if (Math.abs(a.dx * b.dz - b.dx * a.dz) < 0.54) return 0
  }
  const w = Math.max(...node.edges.map((e) => e.width / 2))
  return Math.min(edge.length * 0.37, w + 3.25)
}
export function deckLevel(edge, d) {
  const a = setback(edge.from, edge),
    b = setback(edge.to, edge)
  const t = Math.min(1, Math.max(0, (d - a) / (edge.length - a - b)))
  return edge.from.y + (edge.to.y - edge.from.y) * t
}
export function blockLevel(x, z) {
  const hit = blockAt(x, z, 35)
  if (!hit) return
  const { edge, d, distance } = hit
  return (
    deckLevel(edge, d) + (distance > edge.width * 0.5 + 0.06 ? 0.12 : 0.022)
  )
}

// A shareable, stationary start on the right half of a street. The two
// orders of the same endpoints face opposite ways on a two-way street.
export function blockStart(key) {
  if (!key) return
  const e = edges.find((e) => e.id === key || e.to.id + '~' + e.from.id === key)
  if (!e || e.length < 25) return
  const sign = e.id === key ? 1 : -1,
    d = e.length * 0.5
  // Measure from the centreline. Allow for a parked car and the
  // approaching car's body even on streets with narrow parallel bays.
  const u = Math.min(1.7, e.width * 0.225) * sign
  return {
    s: (e.from.s + e.to.s) * 0.5,
    x: e.from.x + d * e.dx - e.dz * u,
    z: e.from.z + d * e.dz + e.dx * u,
    angle: e.angle + (sign === 1 ? 0 : Math.PI),
    name: e.name,
  }
}
