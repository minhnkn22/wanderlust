// Target the US Model Y Performance (Tesla lists 0–60 with rollout subtracted).
// All internal distances are metres, velocities m/s and time seconds.
export const mph = 0.44704
export const performanceRange = 306 * 1609.344
export const performanceTop = 155 * mph
export const maxCruise = (model) => Math.round(model.top / mph)

export function accelerate(
  v,
  pedal,
  handbrake,
  dt,
  rain,
  limit = performanceTop,
) {
  const speed = Math.abs(v),
    dir = Math.sign(v)
  const rolling = 0.127 + 0.000162 * speed * speed
  const grip = 1 - 0.24 * rain
  const braking = pedal * dir < 0
  // Regenerative lift-off, friction-limited launch, then a constant-power region.
  const motor = Math.min(7.76 * grip, 177 / Math.max(speed, 1))
  const a = handbrake
    ? 11.2 * grip
    : braking
      ? 10.1 * grip
      : !pedal
        ? Math.min(speed * 2, 1.88)
        : 0
  const brake = rolling + a + (speed > limit ? 8 : 0)
  const drive = handbrake || braking ? 0 : pedal * (pedal > 0 ? motor : 4.4)
  return Math.max(
    -10,
    Math.min(
      performanceTop,
      dir * Math.max(0, speed - brake * dt) + drive * dt,
    ),
  )
}
