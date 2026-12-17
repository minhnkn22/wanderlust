import { cliffAt } from './cliffAccess.js'
import { show } from './portMenu.js'
import { worldAt, landing } from './boarding.js'

export function walkChoices(root, p, bay, close, walk) {
  const c = cliffAt(p.x, p.z).site,
    cliffStops = c.stops
  const distance = (q) => Math.round(Math.hypot(q.x - p.x, q.z - p.z)) + ' m'
  const rows = cliffStops.map((q) => [q.id, q.name, q.tip, distance(q)])
  rows.push([
    'car',
    'Back to the car',
    'Walk back and resume driving',
    distance(bay),
  ])
  show(
    root,
    { id: c.id, name: c.tour.roadLabel ?? c.name },
    'Local walks',
    'Coast path · G to take over',
    rows,
    close,
    walk,
  )
}
export function cliffWalk(p, bay, id) {
  const c = cliffAt(p.x, p.z)?.site
  if (!c) return
  const cliffStops = c.stops
  const back = id === 'car',
    stop = cliffStops.find((q) => q.id === id)
  const a = cliffAt(p.x, p.z),
    b = cliffAt(bay.x, bay.z)
  const dest = back ? worldAt(bay, ...landing) : stop
  if (!a || !b || a.site !== b.site || !dest) return
  const stops = []
  const add = (from, to) => {
    const gap = Math.hypot(to.x - from.x, to.z - from.z)
    const n = Math.ceil(gap / 29)
    for (let i = 1; i < n; i++)
      stops.push({
        x: from.x + ((to.x - from.x) * i) / n,
        z: from.z + ((to.z - from.z) * i) / n,
      })
    stops.push(to)
  }
  const here = cliffStops.find(
    (q) =>
      q.via &&
      q.via.some(([x, z]) => Math.hypot(x - a.x, z - a.z) < 32) &&
      a.dist > 11,
  )
  const start = a.link ? c.join : (here?.d ?? a.d),
    finish = back ? (b.link ? c.join : b.d) : stop.d
  const via = (q) => ({ x: q[0] + c.anchor.x, z: q[1] + c.anchor.z })
  if (here) {
    const path = here.via.map(via)
    let near = 0
    for (let i = 1; i < path.length; i++)
      if (
        Math.hypot(path[i].x - p.x, path[i].z - p.z) <
        Math.hypot(path[near].x - p.x, path[near].z - p.z)
      )
        near = i
    for (let i = near; i >= 0; i--) add(stops.at(-1) ?? p, path[i])
  }
  function connector(from, to) {
    const n = Math.ceil(Math.abs(from - to) / 16)
    for (let i = 0; i <= n; i++) {
      const q = c.link.at(from + ((to - from) * i) / Math.max(n, 1), -3.5)
      stops.push({ x: q.x + c.anchor.x, z: q.z + c.anchor.z })
    }
  }
  if (!back || a.link !== b.link || !a.link) {
    if (a.link) connector(a.d, c.link.length - 4)
    const n = Math.ceil(Math.abs(start - finish) / (c.tour.turns ? 6 : 12))
    if (n > 1 || Math.hypot(dest.x - p.x, dest.z - p.z) > 33) {
      add(stops.at(-1) ?? p, c.world(start, c.seaSide * 6.4))
      for (let j = 1; j <= n; j++)
        stops.push(c.world(start + ((finish - start) * j) / n, c.seaSide * 6.4))
    }
    if (back && b.link) connector(c.link.length - 4, b.d)
  } else connector(a.d, b.d)
  if (!back && stop.via)
    for (const q of stop.via) add(stops.at(-1) ?? p, via(q))
  add(stops.at(-1) ?? p, dest)
  return {
    stops,
    byway: stop || true,
    back,
    path: [],
    wait: 0,
    retries: 0,
    wharf: { name: stop?.name || 'your car', streetName: c.name, s: c.s },
  }
}
