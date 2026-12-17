// Quasi-static axle loads and combined slip in the car frame. Positive
// acceleration goes forward. Newtons per kilogram here keep grip independent
// of mass. The optional Rapier renderer never determines driving decisions.
const clip = (x) => Math.max(0, Math.min(1, x))
export const authority = (car) => 10 + 0.34 * car.grip

export function tireForces(
  car,
  requested,
  speed,
  rain,
  sand,
  gravel,
  lock,
  slide = 0,
) {
  const capacity =
    authority(car) * (sand ? 0.68 : gravel ? 0.8 : 1) * (1 - 0.21 * rain)
  const load =
    0.5 -
    Math.max(
      -0.27,
      Math.min(0.27, (requested * car.chassis.lever) / (9.81 * car.axle)),
    )
  const braking = requested * speed < 0
  const distribution = lock ? 0.37 : braking ? 0.68 : car.frontDrive
  const axle = (share, bias) => {
    const limit = capacity * share
    const drive = Math.min(limit, Math.abs(requested) * bias)
    return {
      limit,
      drive,
      side: Math.sqrt(Math.max(0, limit * limit - drive * drive)),
    }
  }
  const front = axle(load, distribution),
    rear = axle(1 - load, 1 - distribution)
  rear.side *= lock ? 0.12 : 1 - 0.82 * slide
  return {
    front,
    rear,
    capacity,
    acceleration: Math.sign(requested) * (front.drive + rear.drive),
    lateral: front.side + rear.side,
  }
}

// Start with the rear brake, carry a slide on throttle and steering, catch it
// on lift or countersteer. Steering alone never triggers a sustained slide.
export function slideInput(previous, dt, speed, steer, hand, throttle) {
  const turn = clip((Math.abs(steer) - 0.16) / 0.42)
  const rolling = clip((speed - 4) / 5)
  const carry = previous * steer > 0 && previous !== 0 && throttle > 0
  const target = hand || carry ? Math.sign(steer) * turn * rolling : 0
  const rate = hand ? 12 : carry ? 5 : previous * steer < 0 ? 16 : 8
  const next = target + (previous - target) * Math.exp(-rate * dt)
  return Math.abs(next) < 0.012 ? 0 : next
}
