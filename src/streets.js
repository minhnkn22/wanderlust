export const distanceTo = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
const foot = new WeakMap(),
  motor = new WeakMap()
// Connect the district street segments at intersections. Short gaps caused by
// vector tile clipping are stitched at a one-metre tolerance.
export function network(data, driving = false) {
  const graphs = driving ? motor : foot
  if (graphs.has(data)) return graphs.get(data)
  const nodes = [],
    grid = new Map(),
    segments = []
  function node(x, z, layer) {
    const key = Math.round(x) + ':' + Math.round(z) + ':' + layer
    if (grid.has(key)) return grid.get(key)
    const n = { x, z, layer, edges: [], i: nodes.length }
    nodes.push(n)
    grid.set(key, n)
    return n
  }
  const ends = new Map()
  for (const [w, line, oneway = 0, layer = 0, kind = 'minor'] of data.roads) {
    if (w < 4 || (driving && !kind)) continue
    for (let j = 2; j < line.length; j += 2) {
      const a = node(line[j - 2], line[j - 1], layer),
        b = node(line[j], line[j + 1], layer)
      // A bridge shares its ends with the approach streets. A crossing
      // between different road levels never creates a junction mid-span.
      for (const n of [j === 2 && a, j === line.length - 2 && b])
        if (n) {
          const key = n.x + ':' + n.z
          if (!ends.has(key)) ends.set(key, new Set())
          ends.get(key).add(n)
        }
      if (a === b) continue
      segments.push({
        a,
        b,
        w,
        oneway,
        layer,
        dx: b.x - a.x,
        dz: b.z - a.z,
        links: [a, b],
      })
    }
  }
  // Search local street cells instead of all pairs across a waterfront.
  const cells = new Map()
  function nearby(segment, insert) {
    const { a, b } = segment,
      found = new Set()
    for (
      let i = Math.floor((Math.min(a.x, b.x) - 2) / 36);
      i <= Math.floor((Math.max(a.x, b.x) + 2) / 36);
      i++
    )
      for (
        let j = Math.floor((Math.min(a.z, b.z) - 2) / 36);
        j <= Math.floor((Math.max(a.z, b.z) + 2) / 36);
        j++
      ) {
        const k = i + ':' + j,
          set = cells.get(k) ?? []
        for (const item of set) found.add(item)
        if (insert) {
          set.push(segment)
          cells.set(k, set)
        }
      }
    return found
  }
  for (let j = 0; j < segments.length; j++) {
    const u = segments[j]
    for (const v of nearby(u, true)) {
      const det = u.dx * v.dz - u.dz * v.dx
      if (u.layer !== v.layer || Math.abs(det) < 0.00001) continue
      const x = v.a.x - u.a.x,
        z = v.a.z - u.a.z
      const t = (x * v.dz - z * v.dx) / det
      if (t < 0 || t > 1) continue
      const f = (x * u.dz - z * u.dx) / det
      if (f < 0 || f > 1) continue
      const n = node(u.a.x + t * u.dx, u.a.z + t * u.dz, u.layer)
      u.links.push(n)
      v.links.push(n)
    }
  }
  // A side street can end slightly shy of a long centerline after simplification.
  for (const segment of segments) {
    const { a, dx, dz, links } = segment
    const denom = dx * dx + dz * dz
    const candidates = new Set()
    for (const other of nearby(segment, false))
      for (const n of other.links) candidates.add(n)
    for (const n of candidates) {
      if (n.layer !== a.layer) continue
      const u = ((n.x - a.x) * dx + (n.z - a.z) * dz) / denom
      if (u <= 0 || u >= 1) continue
      if ((a.x + u * dx - n.x) ** 2 + (a.z + u * dz - n.z) ** 2 < 2.25)
        links.push(n)
    }
  }
  for (const { a, w, links, oneway } of segments) {
    links.sort((p, q) => distanceTo(p, a) - distanceTo(q, a))
    for (let j = 1; j < links.length; j++) {
      const u = links[j - 1],
        v = links[j]
      const cost = distanceTo(u, v) * (w < 7 ? 1.45 : 1)
      if (cost) {
        if (!driving || oneway >= 0) u.edges.push([v, cost, w, oneway])
        if (!driving || oneway <= 0) v.edges.push([u, cost, w, oneway])
      }
    }
  }
  for (const group of ends.values())
    if (group.size > 1) {
      const exits = [...group].flatMap((n) => n.edges)
      for (const n of group) n.edges = exits
    }
  const result = { nodes, segments }
  graphs.set(data, result)
  return result
}
