// The street is sampled in the same local metre frame as the storefronts.
// Intersect the authored road with constant-Z sections. The closest through
// segment wins over service drives running along the same block.
function alignment(roads, lo, hi) {
  const sections = []
  for (const line of roads) {
    const [width, points] = line
    if (width < 7) continue
    for (let i = 2; i < points.length; i += 2) {
      const [x, a, u, b] = points.slice(i - 2, i + 2)
      if (
        Math.min(a, b) > hi ||
        Math.max(a, b) < lo ||
        Math.abs(u - x) > Math.abs(a - b) * 0.65 ||
        a === b
      )
        continue
      const slope = (u - x) / (b - a)
      sections.push({
        line,
        x,
        a,
        b,
        slope,
        r: (width / 2) * Math.hypot(1, slope),
      })
    }
  }
  return (z) => {
    let center = Infinity,
      width = 0,
      road
    for (const { line, a, b, x, slope, r } of sections) {
      if (z < Math.min(a, b) || z > Math.max(a, b)) continue
      const c = x + (z - a) * slope
      if (Math.abs(c) < Math.abs(center)) {
        center = c
        width = r
        road = line
      }
    }
    return { road, z, center, edge: center + width, opposite: center - width }
  }
}
export function streetscape(spec, venues, data, touchesRoad) {
  const street = spec.street
  if (!street) return null
  const fail = (msg) => {
    throw Error('District ' + spec.id + ' / street ' + msg)
  }
  const { start, end, crossing } = street
  if (
    ![start, end, crossing].every(Number.isFinite) ||
    end - start < 10 ||
    end - start > 250 ||
    crossing < start + 3 ||
    crossing > end - 3
  )
    fail('range')
  const section = alignment(data.roads, start, end)
  const corners = [],
    bays = [],
    furniture = [],
    walks = []
  const count = Math.ceil((end - start) / 1.62)
  const lots = venues.slice().sort((a, b) => a.z - b.z)
  const height = (z) =>
    0.014 +
    0.087 * Math.max(0, Math.min(1, (Math.abs(z - crossing) - 1.58) / 1.6))
  for (let i = 0; i <= count; i++) {
    const z = start + (i * (end - start)) / count
    const a = section(z)
    if (!Number.isFinite(a.edge) || Math.abs(a.center) > 5)
      fail('missing road near ' + z)
    const v = lots.reduce((p, q) =>
      Math.abs(q.z - z) < Math.abs(p.z - z) ? q : p,
    )
    a.back = v.x
    a.y = height(z)
    if (a.back - a.edge < 2.5) fail('narrow sidewalk near ' + z)
    corners.push(a)
  }
  for (let i = 1; i < corners.length; i++) {
    const a = corners[i - 1],
      b = corners[i],
      back = Math.min(a.back, b.back)
    const min = Math.max(a.edge, b.edge) + 0.18
    const box = {
      x: (min + back) / 2,
      w: (back - min) / 2,
      z: (a.z + b.z) / 2,
      d: (b.z - a.z) / 2,
    }
    if (
      data.roads.some(
        (line) => line !== a.road && line !== b.road && touchesRoad(box, line),
      )
    )
      continue
    bays.push({ a, b, back })
  }
  const ground = (x, z) => {
    const bay = bays.find(({ a, b, back }) => z >= a.z && z <= b.z && x <= back)
    if (!bay) return 0
    const { a, b } = bay,
      t = (z - a.z) / (b.z - a.z)
    return x >= a.edge + t * (b.edge - a.edge) ? a.y + t * (b.y - a.y) : 0
  }
  for (const v of lots) {
    for (const side of [-1, 1]) {
      const z = v.z + side * 5.95
      if (z < start + 1 || z > end - 1 || Math.abs(z - crossing) < 3.8) continue
      const x = section(z).edge + 0.68
      if (v.x - x < 3.65 || ground(x, z - 1) < 0.08 || ground(x, z + 1) < 0.08)
        continue
      const type =
        side > 0
          ? 'palm'
          : v.kind === 'hotel'
            ? 'lamp'
            : v.kind === 'surf'
              ? 'hydrant'
              : 'garden'
      furniture.push({
        type,
        x,
        z,
        y: ground(x, z),
        radius: type === 'palm' ? 0.23 : type === 'garden' ? 0.43 : 0.16,
        seed: v.seed + side,
      })
    }
  }
  // A clear strip between the furnishing zone and the facade. Split at
  // driveways instead of sending pedestrians across them.
  for (const b of bays) {
    const prev = walks.at(-1)
    if (prev && prev.end === b.a.z) prev.end = b.b.z
    else walks.push({ start: b.a.z, end: b.b.z })
  }
  const paths = walks.filter((w) => w.end - w.start > 9)
  function path(z, side = 0) {
    const b = bays.find(({ a, b }) => z >= a.z && z <= b.z)
    if (!b) return null
    const x = section(z).edge
    const u = Math.min(b.back - 2.64, x + 2.17 + side * 0.38)
    return { x: u, z, y: ground(u, z) }
  }
  const patios = []
  for (const v of lots.filter((v) => v.kind === 'cafe')) {
    for (const side of [-1, 1]) {
      const x = v.x - 1.35,
        z = v.z + 3.23 * side,
        y = ground(x, z)
      if (
        y < 0.09 ||
        x - section(z).edge < 3.18 ||
        [-0.91, 0.91].some((d) => Math.abs(y - ground(x, z + d)) > 0.008)
      )
        continue
      const seats = [-1, 1].map((d) => ({
        x,
        z: z + 0.844 * d,
        angle: d > 0 ? 0 : Math.PI,
        cam: Math.PI * 0.52,
        patio: true,
      }))
      patios.push({ uid: v.uid, x, y, z, accent: v.accent, seats })
    }
  }
  const across = section(crossing)
  return {
    start,
    end,
    crossing,
    corners,
    bays,
    ground,
    section,
    furniture,
    paths,
    path,
    across,
    patios,
  }
}
