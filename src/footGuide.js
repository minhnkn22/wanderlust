// Local walking routes are planned in the active world's horizontal plane.
// Bounded A* returns partial progress for a long approach. Recheck each
// waypoint against the live collision model during movement.
export function walkPath(start, goal, free) {
  const pitch = 0.45,
    limit = 2200
  const open = [],
    cost = new Map(),
    clear = new Map()
  function push(n) {
    let i = open.length
    while (i && open[(i - 1) >> 1].f > n.f) {
      open[i] = open[(i - 1) >> 1]
      i = (i - 1) >> 1
    }
    open[i] = n
  }
  function pop() {
    const n = open[0],
      last = open.pop()
    if (open.length) {
      let i = 0
      while (i * 2 + 1 < open.length) {
        let j = i * 2 + 1
        if (open[j + 1]?.f < open[j].f) j++
        if (last.f <= open[j].f) break
        open[i] = open[j]
        i = j
      }
      open[i] = last
    }
    return n
  }
  function line(a, b) {
    const count = Math.ceil(Math.hypot(b.x - a.x, b.z - a.z) / 0.2)
    for (let i = 1; i <= count; i++)
      if (
        !free(a.x + ((b.x - a.x) * i) / count, a.z + ((b.z - a.z) * i) / count)
      )
        return false
    return true
  }
  const distance = (n) => Math.hypot(goal.x - n.x, goal.z - n.z)
  if (distance(start) < 50 && line(start, goal)) return [goal]
  const id = (a, b) => a * 10000 + b
  const point = (a, b) => ({ x: start.x + a * pitch, z: start.z + b * pitch })
  function allowed(a, b) {
    const key = id(a, b)
    if (!clear.has(key)) {
      const q = point(a, b)
      clear.set(key, free(q.x, q.z))
    }
    return clear.get(key)
  }
  let best = { ...point(0, 0), a: 0, b: 0, g: 0, f: 0 }
  push(best)
  cost.set(0, 0)
  for (let i = 0; open.length && i < limit; i++) {
    const n = pop()
    if (n.g > cost.get(id(n.a, n.b))) continue
    if (distance(n) < distance(best)) best = n
    if (distance(n) < 0.34 || n.g > 60) break
    for (let u = -1; u <= 1; u++)
      for (let v = -1; v <= 1; v++) {
        const a = n.a + u,
          b = n.b + v,
          k = id(a, b),
          g = n.g + pitch * (u && v ? Math.SQRT2 : 1)
        if (
          cost.get(k) <= g ||
          !allowed(a, b) ||
          (u && v && (!allowed(n.a, b) || !allowed(a, n.b)))
        )
          continue
        const p = point(a, b)
        cost.set(k, g)
        push({ ...p, a, b, g, f: g + 1.1 * distance(p), parent: n })
      }
  }
  const path = []
  while (best.parent) {
    path.push(best)
    best = best.parent
  }
  path.reverse()
  const out = []
  let from = start
  for (let i = 0; i < path.length; i++) {
    let j = Math.min(i + 18, path.length - 1)
    while (j > i && !line(from, path[j])) j--
    out.push((from = path[j]))
    i = j
  }
  return out
}
