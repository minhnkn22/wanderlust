// All positions are metres in the car frame (+z rear, -x driver's door).
import { driverSeat } from './cabinSystems.js'
import { ease, pulse } from './rituals.js'
const mix = (a, b, k) => a + (b - a) * k
const delta = (a, b) => Math.atan2(Math.sin(a - b), Math.cos(a - b))
export function worldAt(car, x, z) {
  const c = Math.cos(car.angle),
    s = Math.sin(car.angle)
  return { x: car.x + x * c + z * s, z: car.z - x * s + z * c }
}
export function localAt(car, p) {
  const c = Math.cos(car.angle),
    s = Math.sin(car.angle),
    x = p.x - car.x,
    z = p.z - car.z
  return [x * c - z * s, z * c + x * s]
}
const dist = ([x, z], [a, b]) => Math.hypot(x - a, z - b)
export const landing = [-1.78, 0.36]
export function approachPath(car, foot, free) {
  const start = localAt(car, foot)
  const visible = (a, b) => {
    const n = Math.ceil(dist(a, b) / 0.16)
    for (let j = 1; j <= n; j++) {
      const x = mix(a[0], b[0], j / n),
        z = mix(a[1], b[1], j / n)
      if (
        (Math.abs(x) < 1.19 && Math.abs(z) < 2.63) ||
        !free(worldAt(car, x, z))
      )
        return false
    }
    return true
  }
  // Try both bumpers. Choose the shortest clear route to the handle.
  const options = [[start, landing]]
  for (const end of [-1, 1]) {
    const near = [1.43, end * 2.88],
      far = [-1.54, end * 2.88]
    options.push([start, far, landing], [start, near, far, landing])
  }
  for (const path of options) {
    path.lengthM = path.slice(1).reduce((d, b, i) => d + dist(path[i], b), 0)
  }
  return options
    .sort((a, b) => a.lengthM - b.lengthM)
    .find((path) => path.every((b, i) => !i || visible(path[i - 1], b)))
}
export function walkIn(path, startAngle, seconds) {
  const d = path.lengthM
  const span = d / 1.62 + 0.38
  const f = Math.max(0, Math.min(1, seconds / span))
  const r = Math.min(0.32, 0.32 / span)
  const travel =
    (d *
      (f < r
        ? (f * f) / (2 * r)
        : f > 1 - r
          ? 1 - r - (1 - f) ** 2 / (2 * r)
          : f - r / 2)) /
    (1 - r)
  let s = 0,
    yaw = startAngle,
    x = path[0][0],
    z = path[0][1]
  for (let i = 1; i < path.length; i++) {
    const from = path[i - 1],
      to = path[i],
      l = dist(from, to)
    const h = Math.min(1, Math.max(0, (travel - s) / Math.max(0.001, l)))
    const direction = Math.atan2(from[0] - to[0], from[1] - to[1])
    yaw +=
      delta(direction, yaw) *
      (i === 1 ? ease(seconds, 0, 0.37) : ease(travel, s - 0.33, s + 0.33))
    x += h * (to[0] - from[0])
    z += h * (to[1] - from[1])
    s += l
  }
  return { x, z, yaw, travel, span, stride: pulse(f, 0, r, 1 - r, 1) }
}
export function doorPose(u, finalYaw) {
  const turn = ease(u, 0.135, 0.477),
    stand = ease(u, 0.449, 0.687)
  const lean = pulse(u, 0.105, 0.393, 0.52, 0.698)
  const open = pulse(u, 0.049, 0.326, 0.736, 0.954)
  const swivel = ease(u, 0.157, 0.465)
  const rise = ease(u, 0.382, 0.619)
  const step = ease(u, 0.61, 0.859)
  const x = -0.394 - 0.333 * swivel - 0.648 * rise - 0.405 * step
  // From wherever the seat is set, out past the same point of the sill.
  const z = 0.203 - driverSeat.slide * (1 - swivel) - 0.221 * swivel + 0.052 * rise + 0.326 * step
  const yaw = 1.55 * turn + delta(finalYaw, 1.55) * ease(u, 0.67, 1)
  // Each foot has its own sill clearance and support interval. The left
  // boot bears weight before the pelvis lifts. The right trails the turn.
  const foot = (side) => {
    const left = side === 1
    const swing = left ? ease(u, 0.177, 0.442) : ease(u, 0.315, 0.595)
    const place = left ? ease(u, 0.597, 0.745) : ease(u, 0.752, 0.931)
    const lift = left
      ? pulse(u, 0.166, 0.27, 0.33, 0.442)
      : pulse(u, 0.318, 0.43, 0.49, 0.595)
    const reach = left ? -0.18 : -0.41
    const fx = mix(
      mix(-0.395 - 0.109 * side, left ? -1.318 : -1.244, swing),
      landing[0] - 0.113 * side * Math.cos(finalYaw),
      place,
    )
    const fz = mix(
      mix(-0.27, left ? 0.175 : -0.143, swing) + reach * lift * 0.25,
      landing[1] + 0.113 * side * Math.sin(finalYaw),
      place,
    )
    const dx = fx - x,
      dz = fz - z
    return {
      x: -dx * Math.cos(yaw) + dz * Math.sin(yaw),
      z: -dx * Math.sin(yaw) - dz * Math.cos(yaw),
      lift:
        0.215 * (1 - swing) + 0.266 * lift + 0.107 * Math.sin(Math.PI * place),
      turn: 1.51 * swing + delta(finalYaw, 1.51) * place - yaw,
    }
  }
  return {
    x,
    z,
    yaw,
    open,
    lean,
    stand,
    foot,
    brace: pulse(u, 0.008, 0.132, 0.882, 0.97),
  }
}
