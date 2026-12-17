// Survey data and all sampling in local east/south metres. Only adapters
// translate to the large, double precision highway coordinate frame.
import { ridge } from './highland.js'
import linkData from './builder/cliffLink.json' with { type: 'json' }
import tour from './builder/cliffStops.json' with { type: 'json' }
import pack from './builder/westCliff.json' with { type: 'json' }
import { nodes, localIndex } from './blockGraph.js'
const clamp = (t, a = 0, b = 1) => Math.max(a, Math.min(b, t))
const interp = (p, q, t) => p.map((v, i) => v + (q[i] - v) * t)
export function roundCorners(points) {
  const out = [points[0]]
  for (let i = 1; i < points.length - 1; i++) {
    const a = points[i - 1],
      b = points[i],
      c = points[i + 1]
    for (const [q, sign] of [
      [a, -1],
      [c, 1],
    ]) {
      const l = Math.hypot(b[0] - q[0], b[1] - q[1])
      out.push(interp(b, q, Math.min(0.27, 5 / l)))
    }
  }
  return [...out, points.at(-1)]
}
export function chain(points) {
  let length = 0
  const lines = []
  for (let i = 1; i < points.length; i++) {
    const [x, z] = points[i - 1],
      [X, Z] = points[i],
      len = Math.hypot(X - x, Z - z)
    if (!Number.isFinite(len) || len < 1e-5)
      throw Error('Invalid survey segment ' + i)
    const dx = (X - x) / len,
      dz = (Z - z) / len
    lines.push({
      x,
      z,
      X,
      Z,
      len,
      d: length,
      dx,
      dz,
      angle: Math.atan2(-dx, -dz),
    })
    length += len
  }
  const lookup = localIndex(
    lines,
    ({ x, z, X, Z }) => [
      Math.min(x, X),
      Math.min(z, Z),
      Math.max(x, X),
      Math.max(z, Z),
    ],
    52,
    48,
  )
  function nearest(x, z) {
    function find(list) {
      let min = Infinity,
        best,
        t
      for (const q of list) {
        const a = x - q.x,
          b = z - q.z,
          s = clamp(a * q.dx + b * q.dz, 0, q.len)
        const e = (a - s * q.dx) ** 2 + (b - s * q.dz) ** 2
        if (e < min) {
          min = e
          best = q
          t = s
        }
      }
      return (
        best && {
          ...best,
          x: best.x + t * best.dx,
          z: best.z + t * best.dz,
          d: best.d + t,
          u: (z - best.z) * best.dx - (x - best.x) * best.dz,
          dist: Math.sqrt(min),
        }
      )
    }
    const near = find(lookup(x, z))
    return near?.dist < 52 ? near : find(lines)
  }
  function sample(d) {
    d = clamp(d, 0, length)
    let l = 0,
      r = lines.length - 1
    while (l < r) {
      const m = (l + r + 1) >> 1
      if (lines[m].d > d) r = m - 1
      else l = m
    }
    const q = lines[l]
    return { x: q.x + (d - q.d) * q.dx, z: q.z + (d - q.d) * q.dz }
  }
  function at(d, u = 0) {
    const p = sample(d),
      a = sample(d - 1.75),
      b = sample(d + 1.75)
    const angle = Math.atan2(a.x - b.x, a.z - b.z)
    return { x: p.x + u * Math.cos(angle), z: p.z - u * Math.sin(angle), angle }
  }
  return { lines, nearest, at, length }
}
function elevation(raw, road) {
  const profile = raw.road.map(([x, z], i) => [
    road.nearest(x, z).d,
    raw.heights?.[i] ?? 10,
  ])
  function sample(d) {
    let i = 1,
      j = profile.length - 1
    while (i < j) {
      const m = (i + j) >> 1
      if (profile[m][0] < d) i = m + 1
      else j = m
    }
    const [a, y] = profile[i - 1],
      [b, h] = profile[i]
    return y + (h - y) * clamp((d - a) / Math.max(0.01, b - a))
  }
  return (d) => (sample(d - 6) + 2 * sample(d) + sample(d + 6)) * 0.25
}
export function compileCliff(spec, node, source, trip) {
  if (
    !node ||
    spec.version !== 1 ||
    spec.road.length < 3 ||
    spec.coast.length < 3
  )
    throw Error('Invalid coastal road')
  const anchor = { x: node.x, z: node.z },
    road = chain(roundCorners(roundCorners(spec.road))),
    edge = chain(spec.coast)
  const { at, length } = road
  const roadAt = road.nearest
  const seaSide = spec.seaSide ?? -1
  // A closed polygon supports capes and coastlines on either side of a drive.
  const borders = spec.closure
    ? chain([...spec.coast, ...spec.closure, spec.coast[0]]).lines
    : edge.lines
  const inland = (x, z) => {
    let inside = false
    for (const q of borders)
      if (
        q.x > x !== q.X > x &&
        seaSide * (z - q.z - ((x - q.x) * q.dz) / q.dx) > 0
      )
        inside = !inside
    return inside
  }
  const shore = (x, z) => edge.nearest(x, z).dist * (inland(x, z) ? 1 : -1)
  const link = source && chain(roundCorners(roundCorners(source.road)))
  const height = elevation(spec, road)
  // Join a separate survey to the approach altitude, preserving its own
  // absolute heights once clear of the highway grade.
  const profile =
    trip?.station != null
      ? (d) => {
          const w = clamp((d - 20) / 520)
          const y = ridge.height(node.s)
          return height(d) + (y - height(0)) * (1 - w * w * (3 - 2 * w))
        }
      : height
  const join = link && road.nearest(...source.road.at(-1)).d
  if (link) {
    const h = elevation(source, link)
    const tie = nodes.find((n) => n.id === trip.junction)
    link.begin = link.nearest(tie.x - node.x, tie.z - node.z).d
    const bridge = tie.y + 0.02 - h(link.begin)
    link.level = (d) => h(d) + bridge * clamp(1 - (d - link.begin) / 140)
  }
  function ground(x, z) {
    const r = roadAt(x, z)
    if (link && z < 1100 && x > -240) {
      const q = link.nearest(x, z)
      if (q.dist < r.dist) {
        const w = clamp((r.dist - q.dist) / 25)
        return profile(r.d) * (1 - w) + link.level(q.d) * w
      }
    }
    return profile(r.d)
  }
  const world = (d, u = 0, dir = 1) => {
    const p = at(d, u)
    return {
      x: p.x + node.x,
      z: p.z + node.z,
      angle: p.angle + (dir < 0 ? Math.PI : 0),
      s: node.s,
    }
  }
  const local = (p) => ({ x: p.x - anchor.x, z: p.z - anchor.z })
  const bounds = (points) =>
    points.reduce(
      ([l, t, r, b], [x, z]) => [
        Math.min(l, x),
        Math.min(t, z),
        Math.max(r, x),
        Math.max(b, z),
      ],
      [Infinity, Infinity, -Infinity, -Infinity],
    )
  const roadBounds = bounds([...spec.road, ...(source?.road ?? [])])
  const inside = (x, z, pad = 0) =>
    x >= roadBounds[0] - pad &&
    z >= roadBounds[1] - pad &&
    x <= roadBounds[2] + pad &&
    z <= roadBounds[3] + pad
  return {
    ...spec,
    roadBounds,
    inside,
    seaSide,
    link,
    profile,
    join,
    tour: trip,
    s: node.s,
    anchor,
    local,
    roadAt,
    at,
    length,
    shore,
    ground,
    world,
    inland,
    coastAt: edge.nearest,
  }
}
export const cliff = compileCliff(
  pack,
  nodes.find((n) => n.id === pack.anchor),
  linkData,
  tour,
)
