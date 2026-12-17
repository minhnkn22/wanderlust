// Bring the car into range of the existing parking manoeuvre search.
// Stay on the same side of the divider until we reach the stop line.
import { offshoot, curbOffset } from './townNetwork.js'
import { arc, planReturn } from './recovery.js'
import {
  isControlled,
  controlFrame,
  phase,
  barDistance,
} from './junctionCycle.js'

export function approachPlan(p, hit, free, blocked) {
  const { n, a, d, u } = hit
  const alignment = Math.cos(p.angle - a.angle)
  if (d <= barDistance + 3.4 || Math.abs(alignment) < 0.74) return null
  const gear = alignment > 0 ? -1 : 1
  // Allow for the parked half-width (0.99 m), the live cruise clearance
  // (1.09 m) and a 34 cm steering allowance while leaving the curb.
  const curb = curbOffset(a)
  const offset =
    (Math.sign(u) || -gear) *
    Math.min(a.width * 0.24, curb == null ? a.width / 2 - 1.85 : curb - 2.42)
  let q = p
  const plan = []
  for (let i = 0; i < 170; i++) {
    const [dist, across] = offshoot(n, a, q.x, q.z)
    const left = Math.min(0.85, dist - barDistance - 3.4)
    if (left < 0.015) break
    const toward =
      a.angle + (gear > 0 ? Math.PI : 0) + Math.atan2(offset - across, 4.4)
    const k =
      gear * Math.max(-0.21, Math.min(0.21, 0.56 * Math.sin(toward - q.angle)))
    for (let j = 0; j < 2; j++) {
      q = arc(q, k, left * gear * 0.5)
      if (!free(q) || blocked(q)) return null
    }
    plan.push({ k, left, gear })
  }
  return plan.length ? plan : null
}
export function canEnter({ n, a }, time) {
  if (!isControlled(n)) return true
  const frame = controlFrame(n)
  const { axis } = frame.approaches[n.entries.length + n.arms.indexOf(a)]
  return (
    phase(time, axis, frame.offset) === 2 &&
    phase(time + 3.5, axis, frame.offset) === 2
  )
}
export function exitPlan(p, { n, a }, dir, free, blocked, target) {
  // Aim for the outbound straight. The nearest tangent at a rounded
  // right-angle corner would leave the car diagonally across traffic.
  const exit = n.entries.find((e) => e.dir === -dir)
  // At a cross street a straight, circular fillet and straight departure
  // have a closed-form solution. Solve the tangent length in the outbound
  // frame. An outward-facing car backs up through the fillet first.
  const delta = Math.atan2(
    Math.sin(exit.angle - p.angle),
    Math.cos(exit.angle - p.angle),
  )
  const gear = Math.cos(a.angle - p.angle) > 0 ? -1 : 1
  const c = Math.cos(exit.angle),
    s = Math.sin(exit.angle)
  const lateral = (q) => (q.x - n.x) * c - (q.z - n.z) * s
  const forward = (q) => (n.x - q.x) * s + (n.z - q.z) * c
  const rate = gear * Math.sin(delta)
  if (Math.abs(rate) > 0.35)
    for (const radius of [6.8, 5.7, 4.7, 8.5, 10]) {
      const k = (gear * Math.sign(delta)) / radius
      const turnLength = Math.abs(delta) * radius
      const side = lateral(arc(p, k, gear * turnLength))
      const start = (target - side) / rate
      if (start < 0 || start > 25) continue
      const corner = arc(p, 0, gear * start)
      const end = arc(corner, k, gear * turnLength)
      const straight = 15 - forward(end)
      if (straight <= 0 || straight > 32) continue
      const plan = [
        { k: 0, left: start, gear },
        { k, left: turnLength, gear },
        { k: 0, left: straight, gear: 1 },
      ].filter((q) => q.left > 0.001)
      let here = p
      const clear = plan.every((piece) => {
        const steps = Math.ceil(piece.left / 0.33)
        for (let j = 1; j <= steps; j++) {
          const q = arc(here, piece.k, (piece.left * piece.gear * j) / steps)
          if (!free(q) || blocked(q)) return false
          if (j === steps) here = q
        }
        return true
      })
      if (clear) return plan
    }
  return planReturn(
    p,
    { x: n.x, z: n.z, angle: exit.angle },
    1,
    free,
    blocked,
    target,
    13,
  )
}
