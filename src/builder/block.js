// A local frame per mapped street segment. u runs down the street, v across it.
export function blocks(roads, district) {
  const segments = [],
    nodes = new Map()
  if (!district) return segments
  for (const [width, line, , layer, kind] of roads) {
    if (layer || !kind || width < 8 || width > 16) continue
    for (let i = 2; i < line.length; i += 2) {
      const x = line[i - 2],
        z = line[i - 1],
        dx = line[i] - x,
        dz = line[i + 1] - z
      const length = Math.hypot(dx, dz)
      if (length < 0.1 || Math.max(x, x + dx) < district.inlandFrom) continue
      const c = dx / length,
        s = dz / length
      const point = (u, v) => ({ x: x + c * u - s * v, z: z + s * u + c * v })
      function corner(x, z) {
        const id = x + '/' + z
        if (!nodes.has(id)) nodes.set(id, { count: 0, span: 0 })
        const node = nodes.get(id)
        node.count++
        node.span = Math.max(node.span, width)
        return node
      }
      const seed =
        Math.imul(10 * x, 73856093) ^
        Math.imul(10 * z, 19349663) ^
        Math.imul(length * 10, 83492791)
      segments.push({
        length,
        width,
        c,
        s,
        point,
        seed,
        ends: [corner(x, z), corner(line[i], line[i + 1])],
      })
    }
  }
  return segments
}

export function frontage(poly, road) {
  let result = null,
    best = Infinity
  for (let i = 2; i < poly.length; i += 2) {
    const dx = poly[i] - poly[i - 2],
      dz = poly[i + 1] - poly[i - 1],
      w = Math.hypot(dx, dz)
    if (w < 4) continue
    const x = poly[i] - dx * 0.5,
      z = poly[i + 1] - dz * 0.5
    const dot = ((road.x - x) * dx + (road.z - z) * dz) / w
    const score =
      Math.hypot(road.x - x, road.z - z) +
      Math.abs(dot) * 0.34 -
      Math.min(w, 14) * 0.21
    if (score >= best) continue
    best = score
    const side = (road.x - x) * dz - (road.z - z) * dx > 0 ? 1 : -1
    result = { x, z, c: dx / w, s: dz / w, w, side, i }
  }
  return result
}

// Vector tiles may have two intersecting centre lines without a shared vertex.
// Compute the usable paint intervals along a segment, merging divided roads.
export function paintIntervals(segments) {
  const grid = new Map()
  for (const a of segments) {
    a.gaps = []
    const start = a.point(0, 0),
      end = a.point(a.length, 0)
    const seen = new Set()
    for (
      let i = Math.floor(Math.min(start.x, end.x) / 64);
      i <= Math.floor(Math.max(start.x, end.x) / 64);
      i++
    )
      for (
        let j = Math.floor(Math.min(start.z, end.z) / 64);
        j <= Math.floor(Math.max(start.z, end.z) / 64);
        j++
      ) {
        const id = i + '/' + j
        if (!grid.has(id)) grid.set(id, [])
        const cell = grid.get(id)
        for (const b of cell) {
          if (seen.has(b)) continue
          seen.add(b)
          const sin = a.c * b.s - a.s * b.c
          if (Math.abs(sin) < 0.65) continue
          const q = b.point(0, 0),
            x = q.x - start.x,
            z = q.z - start.z
          const u = (x * b.s - z * b.c) / sin,
            v = (x * a.s - z * a.c) / sin
          if (
            u < -0.01 ||
            u > a.length + 0.01 ||
            v < -0.01 ||
            v > b.length + 0.01
          )
            continue
          const ra = b.width / (2 * Math.abs(sin)) + 0.55,
            rb = a.width / (2 * Math.abs(sin)) + 0.55
          a.gaps.push([u - ra, u + ra])
          b.gaps.push([v - rb, v + rb])
        }
        cell.push(a)
      }
  }
  for (const seg of segments) {
    seg.runs = []
    let from = 0
    for (const [a, b] of seg.gaps.sort((a, b) => a[0] - b[0])) {
      if (a - from > 9) seg.runs.push([from, a])
      from = Math.max(from, b)
    }
    if (seg.length - from > 9 || !seg.gaps.length)
      seg.runs.push([from, seg.length])
  }
  return segments
}
