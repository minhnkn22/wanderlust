// Distance drives the clock. One cycle contains two contacts.
const tau = 2 * Math.PI
const smooth = (x) => {
  const t = Math.min(1, Math.max(0, x))
  return t * t * (3 - 2 * t)
}
export const phaseRate = (run) => tau / (1.47 + 1.55 * run)
export const stanceWidth = (run, stride) =>
  0.102 - stride * (0.032 + run * 0.016)
export function ankle(phase, dir, run, stride, water = 0) {
  const step = phase / tau + (dir === 1 ? 0.5 : 0)
  const t = step - Math.floor(step)
  const contact = 0.505 - 0.261 * run
  const distance = tau / phaseRate(run)
  // At running speed, land closer to the centre of mass and sweep back
  // further during push-off. Tangents match across the cycle boundary.
  const front = 0.347 - 0.093 * run
  const swing = Math.max(0, (t - contact) / (1 - contact))
  const z = front + (smooth(swing) - t) * distance
  const landing = 1 - smooth(t / 0.09) + smooth((swing - 0.78) / 0.22)
  const push =
    smooth((t - (0.431 - 0.264 * run)) / 0.133) *
    (1 - smooth((swing - 0.3) / 0.46))
  const pitch =
    stride * (push * (0.72 + 0.49 * run) - landing * (0.23 - 0.14 * run))
  const lift =
    (0.061 + 0.226 * run + 0.143 * water) * Math.sin(Math.PI * swing) ** 2
  return {
    z: z * stride,
    lift: lift * stride + sole(pitch),
    pitch,
    swing,
    t,
    water,
  }
}
// Rock about the heel, then about the ball of the foot, rather than
// dragging the toe through the floor as the supporting leg extends.
function sole(pitch) {
  return Math.max(
    0,
    Math.sin(pitch) * (pitch < 0 ? -0.065 : 0.157) -
      0.109 * (1 - Math.cos(pitch)),
  )
}
export function measuredStep(step, track, dir, stride, run) {
  const i = dir === 1 ? 13 : 17
  const { swing, t } = step
  const w = smooth(swing * 5) * smooth((1 - swing) * 6)
  const roll =
    smooth((t - (0.431 - 0.264 * run)) / 0.135) *
    (1 - smooth((swing - 0.25) / 0.27))
  const pitch = step.pitch + (track(i + 1) * stride - step.pitch) * w * 0.84
  const lift = Math.max(
    sole(pitch),
    step.lift +
      (track(i) * stride - step.lift) * w * 0.78 +
      w * stride * 0.09 * step.water,
  )
  return {
    ...step,
    pitch,
    lift,
    z:
      step.z +
      (track(i + 3) * stride - step.z) * w * (0.75 - 0.29 * run) +
      roll * stride * 0.036,
    lateral: (track(i + 2) - dir * 0.046) * stride * w * 0.56,
  }
}

// Store the loaded ankle in world space across steering and speed changes.
// A hard pivot releases the lock before the legs can cross. Fade through
// toe-off so the swing arc inherits the last small correction.
export function supportFoot() {
  let plant
  return (root, step, x, run, stride, active) => {
    const yaw = root.rotation.y,
      c = Math.cos(yaw),
      s = Math.sin(yaw)
    const phase = step.t,
      release = 0.43 - 0.263 * run
    if (!active || stride < 0.16 || phase > release + 0.101) {
      plant = null
      return x
    }
    if (!plant || phase < plant.t) {
      plant = {
        x: root.position.x + c * x + s * step.z,
        z: root.position.z - s * x + c * step.z,
        t: phase,
        yaw,
      }
    }
    const dx = plant.x - root.position.x,
      dz = plant.z - root.position.z
    const lateral = dx * c - dz * s - x,
      forward = dx * s + dz * c - step.z
    plant.t = phase
    const weight =
      (1 - smooth((phase - release) / 0.1)) *
      smooth((stride - 0.16) / 0.39) *
      (1 - smooth((Math.abs(yaw - plant.yaw) - 0.39) / 0.58)) *
      (1 - smooth((Math.hypot(lateral, forward) - 0.055) / 0.13))
    step.z += forward * weight
    step.turn = weight * Math.max(-0.28, Math.min(0.28, plant.yaw - yaw))
    return Math.sign(x) * Math.max(0.037, Math.sign(x) * (x + lateral * weight))
  }
}

// Periodic cubic interpolation keeps velocity continuous when the loop wraps.
export function sampleTrack(clip, phase, i) {
  const n = clip.length
  const frame = ((((phase / tau) % 1) + 1) % 1) * n
  const f = Math.floor(frame),
    u = frame - f
  const a = clip[(f + n - 1) % n][i],
    b = clip[f % n][i]
  const c = clip[(f + 1) % n][i],
    d = clip[(f + 2) % n][i]
  return (
    b +
    0.5 *
      u *
      (c - a + u * (2 * a - 5 * b + 4 * c - d + u * (3 * (b - c) + d - a)))
  )
}
