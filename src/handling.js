import { authority, tireForces } from './tireForces.js'
// Manual controller. SI units, positive steering to the left. The rack value
// stays linear so handoffs, front wheels and the cockpit all see one angle.
const bound = (value, cap) => Math.max(-cap, Math.min(cap, value))

export function wheelLimit(car, speed, mode) {
  if (mode === 'touring') return car.turn / (1 + 0.029 * speed * speed)
  // Blend from the parking circle to a constant lateral acceleration budget.
  const lock = Math.tan(car.turn)
  const ratio = (speed * speed * lock) / (authority(car) * car.axle)
  return Math.atan(lock / Math.hypot(1, ratio))
}

export function rackInput(rack, key, dt, mode) {
  const rate =
    mode === 'touring' ? (key ? 6 : 10) : !key ? 20 : rack * key < 0 ? 14 : 8
  return key + (rack - key) * Math.exp(-rate * dt)
}

export function corner(
  car,
  mode,
  dt,
  speed,
  angle,
  heading,
  rack,
  hand,
  beach,
  rain,
  gravel = false,
  input,
) {
  const wheelAngle = rack * wheelLimit(car, speed, mode)
  const omega = (speed * Math.tan(wheelAngle)) / car.axle
  const v = Math.abs(speed)
  const arcade = mode !== 'touring'
  const slide = arcade ? Math.abs(input?.slide || 0) : 0
  const tires =
    arcade &&
    tireForces(
      car,
      input?.acceleration || 0,
      speed,
      rain,
      beach,
      gravel,
      hand,
      slide,
    )
  const grip = arcade
    ? tires.capacity
    : (hand ? 3.1 : beach ? 5.4 : (10.5 * car.grip) / 9) * (1 - 0.26 * rain)
  // Keep some assisted steering under heavy braking. The front axle
  // still points into the turn when rear grip breaks away.
  const available = arcade ? Math.max(grip * 0.48, tires.lateral) : grip
  const yawCap = arcade
    ? hand
      ? grip * 1.55
      : available + grip * 0.76 * slide
    : (hand ? 21 : 11.3) * (1 - 0.2 * rain)
  const yaw = bound(
    omega * (hand ? (arcade ? 1.65 : 2.15) : 1 + 0.48 * slide),
    yawCap / Math.max(5, v),
  )
  angle += yaw * dt
  let slip = Math.atan2(Math.sin(angle - heading), Math.cos(angle - heading))
  if (arcade) {
    // Catch the tail on release. Bound the body/velocity difference even
    // under prolonged handbraking so a turn cannot become a backward slide.
    // Ease the nose toward the actual velocity when the driver lets go,
    // leaving small cornering slip alone. Steering takes priority.
    if (!hand && Math.abs(slip) > 0.045) {
      const excess = slip - bound(slip, 0.045)
      const correction = excess * -Math.expm1(-4.5 * (1 - Math.abs(rack)) * dt)
      angle -= correction
      slip -= correction
    }
    const response = hand
      ? 3
      : (10 + car.grip) * (beach ? 0.68 : gravel ? 0.78 : 1) * (1 - 0.22 * rain)
    const target = !hand && slide ? input.slide * 0.265 : 0
    const follow = (slip - target) * -Math.expm1(-response * dt)
    const step = bound(
      follow,
      ((hand ? grip * 0.43 : available * 1.55) * dt) / Math.max(3, v),
    )
    // Keep the same absolute limit on release. Switching to a smaller
    // limit mid-drift used to snap travel direction by up to 0.20 radians.
    heading += slip - bound(slip - step, 0.38)
  } else {
    heading += bound(
      slip * Math.min(1, dt * car.grip),
      (grip * dt) / Math.max(3, v),
    )
  }
  // Feed the sound mixer and tire tracks separately. Scrub builds before
  // leaving rubber and fades when the tires regain grip or come to rest.
  const scrub =
    Math.min(1, v / 11) *
    Math.min(1, Math.max(0, (Math.abs(slip) - 0.045) / 0.22, hand ? 0.72 : 0))
  const slipping = v > 2 && (Math.abs(slip) > 0.15 || !!hand || slide > 0.55)
  if (arcade && input) speed += (tires.acceleration - input.acceleration) * dt
  speed *= Math.exp(
    -Math.abs(Math.sin(slip)) *
      dt *
      (hand ? 1.2 : arcade ? 0.38 - 0.17 * slide : 0.63),
  )
  return { speed, angle, heading, wheelAngle, slipping, scrub }
}
