import { worldAt } from '../boarding.js'

// One graded path shared by the map, walking controller, pavement and
// terrain. Miter joins ensure that adjoining street strips share an edge.
export function layoutLink(plan, anchor, end) {
  const points = [],
    segments = []
  const extend = (p, name) => {
    const a = points.at(-1)
    if (a) {
      const dx = p.x - a.x,
        dz = p.z - a.z,
        len = Math.hypot(dx, dz)
      if (!(len > 0.01)) throw Error('Invalid waterfront approach segment')
      segments.push({ a, b: p, len, nx: dz / len, nz: -dx / len, name })
      p.s = a.s + len
    } else p.s = 0
    points.push(p)
  }
  for (const [name, path] of plan.paths)
    for (const [x, z] of path) extend(worldAt(anchor, x, z), name)
  extend({ ...end }, plan.paths.at(-1)[0])
  const length = points.at(-1).s
  for (const [i, p] of points.entries()) {
    const a = segments[Math.max(0, i - 1)],
      b = segments[Math.min(i, segments.length - 1)]
    const norm = 1 + a.nx * b.nx + a.nz * b.nz
    if (norm < 0.5) throw Error('Waterfront approach doubles back')
    p.nx = (a.nx + b.nx) / norm
    p.nz = (a.nz + b.nz) / norm
    p.y = anchor.y + 0.15 + ((end.y - anchor.y - 0.15) * p.s) / length
  }
  const half = plan.width / 2
  function locate(p, pad = 0) {
    let best,
      limit = (half + pad) ** 2
    for (const { a, b, len, nx, nz, name } of segments) {
      const u = p.x - a.x,
        v = p.z - a.z
      if (Math.abs(u) > len + half + pad || Math.abs(v) > len + half + pad)
        continue
      const d = Math.max(0, Math.min(len, v * nx - u * nz))
      const gap = (u + nz * d) ** 2 + (v - nx * d) ** 2
      if (gap >= limit) continue
      best = {
        height: a.y + ((b.y - a.y) * d) / len,
        name,
        distance: Math.sqrt(gap),
        station: a.s + d,
      }
      limit = gap
    }
    return best
  }
  return {
    points,
    segments,
    half,
    locate,
    start: points[0],
    near: (p, pad) => !!locate(p, pad),
  }
}
