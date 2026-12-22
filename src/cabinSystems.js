import { MathUtils } from 'three'

// Vehicle-local metres, +X right, +Y up, -Z forward. Yaw and tilt in
// degrees, positive yaw points a reflected ray toward the car's right.
// Art fit against our original cabin mesh. These are not measured optics.

// The driver's seat, set `slide` metres forward of where the seats are
// modelled. The eye is the camera's. The seat, the body in it, the mirrors,
// the glass lighting and getting in and out all follow from here.
const slide = 0.12
export const driverSeat = {
  slide,
  eye: [-0.394, 1.34, 0.252 - slide],
  // Looking left, keep the eye above the near shoulder until the gaze
  // clears the collar. Both directions finish between the headrests.
  lookBack(seat, orbit) {
    const back = (1 - Math.cos(orbit)) * 0.5
    const left = Math.sin(orbit)
    const over = MathUtils.smoothstep(back, 0.25, 0.75) * MathUtils.smoothstep(left, 0, 0.32)
    seat.x += back * 0.376 - 0.09 * left - 0.58 * over * left * back
    seat.z += 0.12 * over - back * 0.061
    seat.y += 0.115 * over
  },
}
export const driverOptics = {
  mirrors: {
    left: {
      center: [-1.033, 1.122, -0.616],
      span: [0.212, 0.12],
      toe: 0.32,
      yaw: -18,
      tilt: -7,
      fov: 26,
    },
    center: {
      center: [0.018, 1.565, -0.668],
      span: [0.288, 0.085],
      toe: 0,
      yaw: 0,
      tilt: -4,
      fov: 16,
    },
    right: {
      center: [1.033, 1.122, -0.616],
      span: [0.212, 0.12],
      toe: -0.32,
      yaw: 18,
      tilt: -7,
      fov: 26,
    },
  },
  parking: { center: [0, 0.94, 2.33], tilt: -0.42, fov: 76, wheelbase: 2.89 },
}
const clamp = (v, cap) =>
  Number.isFinite(v) ? Math.max(-cap, Math.min(cap, v)) : 0

export function mirrorSettings(input, optics = driverOptics) {
  return Object.fromEntries(
    Object.keys(optics.mirrors).map((id) => [
      id,
      { yaw: clamp(input?.[id]?.yaw, 13), tilt: clamp(input?.[id]?.tilt, 9) },
    ]),
  )
}

export function mirrorLook(lens, offset, eyeHeight = 0) {
  // Sliders express changes to the reflected view, in degrees.
  // Higher eyes see more ground, proportional to eye-to-glass distance.
  const [x, y, z] = lens.center
  const [eyeX, eyeY, eyeZ] = driverSeat.eye
  const offsetY = Math.atan2(
    eyeHeight,
    Math.hypot(x - eyeX, y - eyeY, z - eyeZ),
  )
  return {
    yaw: ((lens.yaw + (offset?.yaw || 0)) * Math.PI) / 180,
    pitch: ((lens.tilt + (offset?.tilt || 0)) * Math.PI) / 180 - offsetY,
  }
}

export function directionGear(previous, speed, pedal, parked, auto, backing) {
  if (parked) return 'P'
  if (speed < -0.05) return 'R'
  if (speed > 0.05) return 'D'
  if (auto) return backing ? 'R' : 'D'
  if (pedal) return pedal < 0 ? 'R' : 'D'
  return previous || 'P'
}

export const wiperModes = ['Auto', 'Off', 'I', 'II', 'III', 'IV']
export function advanceBlades(state, dt, mode, rain, speed) {
  if (mode !== state.mode) {
    state.mode = mode
    state.wait = 0
  }
  const intermittent = mode === 2 || mode === 3
  state.wait = Math.max(0, (state.wait || 0) - dt)
  const rate = [
    rain > 0.07 ? 2.95 + 2.2 * rain + Math.min(1, Math.abs(speed) * 0.028) : 0,
    0,
    4.15,
    4.15,
    4.22,
    6.48,
  ][mode || 0]
  const cycle = 2 * Math.PI
  state.hz = state.wait ? 0 : rate || (state.phase ? 5 : 0)
  // Preserve the age of the previous return stroke, even while parked.
  // This keeps rain from popping in or out between intermittent passes.
  state.parkAge = Math.min(20, (state.parkAge ?? 20) + dt)
  state.phase += dt * state.hz
  if (state.phase >= cycle) {
    state.parkAge = (state.phase - cycle) / state.hz
    state.lastRate = state.hz
    state.phase = rate && !intermittent ? state.phase % cycle : 0
    if (intermittent) state.wait = mode === 2 ? 3.6 : 1.4
    if (!rate || intermittent) state.hz = 0
  }
  return (state.angle = 0.054 + 0.729 * (1 - Math.cos(state.phase)))
}
