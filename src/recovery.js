// Oriented footprint overlap in metres, tested on both cars' axes.
// A negative result is a separating distance. No body is given priority.
export function clearanceHit(a, b, normal) {
  const x = b.x - a.x,
    z = b.z - a.z
  if (x * x + z * z > 31) return -1
  const s = Math.abs(Math.sin(a.angle - b.angle)),
    c = Math.abs(Math.cos(a.angle - b.angle))
  const w = 1.03 * (1 + c) + 2.42 * s,
    l = 2.42 * (1 + c) + 1.03 * s
  const ac = Math.cos(a.angle),
    as = Math.sin(a.angle),
    bc = Math.cos(b.angle),
    bs = Math.sin(b.angle)
  const ax = x * ac - z * as,
    az = z * ac + x * as,
    bx = x * bc - z * bs,
    bz = z * bc + x * bs
  const da = w - Math.abs(ax),
    ea = l - Math.abs(az),
    db = w - Math.abs(bx),
    eb = l - Math.abs(bz)
  const depth = Math.min(da, ea, db, eb)
  if (normal) {
    const first = depth === da || depth === ea
    const side = depth === da || depth === db
    const cs = first ? ac : bc,
      sn = first ? as : bs
    const sign = Math.sign(first ? (side ? ax : az) : side ? bx : bz) || 1
    normal.x = (side ? cs : sn) * sign
    normal.z = (side ? -sn : cs) * sign
  }
  return depth
}

export function arc(a, k, metres) {
  const turn = metres * k,
    mid = a.angle + turn * 0.5
  const chord = k === 0 ? metres : (2 * Math.sin(0.5 * turn)) / k
  return {
    x: a.x - Math.sin(mid) * chord,
    z: a.z - Math.cos(mid) * chord,
    angle: a.angle + turn,
  }
}

// Low-speed Hybrid A* in the local road frame. Expand a bounded number
// of constant-curvature segments, testing the body throughout each arc.
const segment = 1.88
export function planReturn(p, road, dir, free, blocked, target, exit = 0) {
  const angle = road.angle + (dir < 0 ? Math.PI : 0)
  const c = Math.cos(angle),
    s = Math.sin(angle)
  const open = [],
    seen = new Map()
  function offer(a, parent, k, gear, cost) {
    const x = (a.x - road.x) * c - (a.z - road.z) * s
    const z = (a.z - road.z) * c + (a.x - road.x) * s
    const yaw = Math.atan2(Math.sin(a.angle - angle), Math.cos(a.angle - angle))
    if (Math.abs(z) > 26 || Math.abs(x) > 32) return
    const key = [
      Math.round(x * 1.5),
      Math.round(z),
      Math.round(yaw * 7),
      gear,
    ].join()
    if (seen.get(key) <= cost) return
    seen.set(key, cost)
    const miss = Math.abs(x - target)
    const remaining = exit ? Math.max(0, exit + z) : 0
    const error = Math.hypot(miss, remaining) + Math.abs(yaw) * 5
    open.push({
      a,
      parent,
      k,
      gear,
      cost,
      miss,
      remaining,
      yaw,
      score: cost + error * 1.65,
    })
  }
  offer(p, null, 0, 0, 0)
  for (let i = 0; i < 330 && open.length; i++) {
    let best = 0
    for (let j = 1; j < open.length; j++)
      if (open[j].score < open[best].score) best = j
    const q = open[best]
    open[best] = open[open.length - 1]
    open.pop()
    if (
      q.parent &&
      q.remaining === 0 &&
      q.miss < (target < 2 ? 0.31 : 0.82) &&
      Math.abs(q.yaw) < 0.25 &&
      [2, 4, 6, 8, 10].every((d) => !blocked(arc(q.a, 0, d)))
    ) {
      const plan = []
      for (let n = q; n.parent; n = n.parent)
        plan.unshift({ gear: n.gear, k: n.k, left: segment })
      return plan
    }
    for (const gear of [1, -1])
      for (const k of [0, 0.222, -0.222, 0.111, -0.111]) {
        let a
        for (let j = 1; j <= 5; j++) {
          a = arc(q.a, k, (gear * segment * j) / 5)
          if (!free(a) || blocked(a)) {
            a = null
            break
          }
        }
        if (a)
          offer(
            a,
            q,
            k,
            gear,
            q.cost +
              segment +
              (gear < 0 ? 0.52 : 0) +
              (q.gear && gear !== q.gear ? 3.7 : 0) +
              Math.abs(q.k - k) * 1.6,
          )
      }
  }
  return null
}

export function manoeuvre(p, plan, dt, cruise = 4.3) {
  const { gear, k } = plan[0]
  let remaining = 0,
    cap = gear > 0 ? cruise : 2.6
  for (const piece of plan) {
    if (piece.gear !== gear) break
    // Carry speed on a long block but reserve enough distance to slow
    // for every curve in the next braking window (2.6 m/s² lateral).
    if (cruise > 4.3 && Math.abs(piece.k) > 0.001)
      cap = Math.min(cap, Math.sqrt(2.6 / Math.abs(piece.k) + 5.4 * remaining))
    remaining += piece.left
    if (remaining > (cruise * cruise) / 5 + 1 && cruise > 4.3) break
  }
  const speed = Math.abs(p.speed)
  const target = Math.min(cap, Math.sqrt(5.6 * remaining))
  const next = Math.max(speed - 3.1 * dt, Math.min(speed + 2.4 * dt, target))
  const ds = Math.min(((speed + next) * dt) / 2, plan[0].left)
  Object.assign(p, arc(p, k, ds * gear))
  plan[0].left -= ds
  if (plan[0].left < 1e-5) plan.shift()
  p.speed = plan[0]?.gear === gear ? next * gear : 0
  return k
}
