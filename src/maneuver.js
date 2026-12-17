// Hybrid A*: retain continuous car poses while merging equivalent search
// states. Yield between small batches so recovery cannot monopolize a frame.
const wrap = (a) => Math.atan2(Math.sin(a), Math.cos(a))
const gap = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
export function* maneuver(start, goal, free, budget = 620) {
  if (gap(start, goal) > 29 || !free(start) || !free(goal)) return null
  const key = (q) =>
    Math.round(q.x * 1.6) +
    '/' +
    Math.round(q.z * 1.6) +
    '/' +
    Math.round(wrap(q.angle) * 5) +
    '/' +
    q.gear
  const costs = new Map(),
    open = [{ ...start, g: 0, f: 0, gear: 1 }]
  while (open.length && budget-- > 0) {
    if (budget % 13 === 0) yield
    let i = 0
    for (let j = 1; j < open.length; j++) if (open[j].f < open[i].f) i = j
    const [q] = open.splice(i, 1)
    if (costs.get(key(q)) < q.g) continue
    if (gap(q, goal) < 1.18 && Math.abs(wrap(goal.angle - q.angle)) < 0.29) {
      const path = []
      for (let a = q; a.from; a = a.from) path.push(a.arc)
      const end = {
        ...goal,
        gear: q.gear,
        angle: q.angle + wrap(goal.angle - q.angle),
      }
      return [...path.reverse().flat(), end]
    }
    for (const gear of [1, -1])
      for (const curve of [0, 1, -1]) {
        const arc = []
        let { x, z, angle } = q
        const da = curve * gear * 0.075
        for (let k = 0; k < 4; k++) {
          x -= 0.4 * gear * Math.sin(angle + da / 2)
          z -= 0.4 * gear * Math.cos(angle + da / 2)
          angle += da
          arc.push({ x, z, angle, gear })
        }
        const next = arc.at(-1),
          k = key(next)
        const g =
          q.g +
          1.6 +
          (gear !== q.gear ? 2.4 : 0) +
          (gear === -1 ? 0.35 : 0) +
          Math.abs(curve) * 0.11
        if ((costs.get(k) ?? Infinity) <= g || !arc.every(free)) continue
        const f =
          g +
          1.35 * gap(next, goal) +
          3.75 * Math.abs(wrap(next.angle - goal.angle))
        costs.set(k, g)
        open.push({ ...next, g, f, arc, from: q })
      }
  }
  return null
}
export function crawl(path, p, dt, free) {
  const next = path[0]
  if (!next) return 'joined'
  const d = gap(p, next)
  if (p.speed * next.gear < 0) {
    p.speed = Math.sign(p.speed) * Math.max(0, Math.abs(p.speed) - 4 * dt)
    return 'shift'
  }
  const speed = Math.min(
    Math.abs(p.speed) + dt * 2.1,
    next.gear === 1 ? 2.55 : 1.6,
  )
  const t = Math.min(1, (speed * dt) / Math.max(0.00001, d))
  const q = {
    x: p.x + (next.x - p.x) * t,
    z: p.z + (next.z - p.z) * t,
    angle: p.angle + wrap(next.angle - p.angle) * t,
  }
  if (!free(q)) {
    p.speed = 0
    return 'obstructed'
  }
  Object.assign(p, q, { speed: next.gear * speed })
  if (t === 1) path.shift()
  return 'maneuver'
}
