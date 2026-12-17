// Pure kinematics. Metres in the midpoint-of-axles frame, +x right, +y up,
// -z forward. Angles in radians. See lab/vehicles/README.md for provenance.
import profile from '../lab/vehicles/juniper.json' with { type: 'json' }
import { driverOptics } from './cabinSystems.js'
export const juniper = { ...profile, optics: driverOptics }
const clamp = (n) => Math.min(1, Math.max(0, n))
const smooth = (n) => ((n = clamp(n)), n * n * (3 - 2 * n))
export function wheelFit(spec, axle, side) {
  const [track, sectionMm, ratio, rimInches] = axle < 0 ? spec.front : spec.rear
  const width = sectionMm / 1000
  const radius = rimInches * 0.0127 + (width * ratio) / 100
  return {
    radius,
    width,
    x: (side * track) / 2,
    z: (axle * spec.wheelbase) / 2,
  }
}
// The latch operates even before the panel leaves its seal. For open panes,
// take up the last few mm of travel so the glass does not rattle in its guides.
export function doorTravel(part, open, phase, aperture = 0) {
  const latch =
    phase == null
      ? smooth(open * 14)
      : smooth(phase / 0.049) * smooth((1 - phase) / 0.046)
  const grip =
    phase == null
      ? 0
      : smooth((1 - phase) / 0.034) * smooth((phase - 0.72) / 0.184)
  return {
    yaw: open > 0 ? part.angle * clamp(open) : 0,
    drop: part.drop * latch * (1 - 2 * smooth((aperture - 0.85) / 0.14)),
    handle: part.lever * grip,
  }
}
export function chargingPose(part, previous, charging, seconds) {
  const phase = clamp(
    previous + (Math.max(0, seconds) * (charging ? 1 : -1)) / part.duration,
  )
  return {
    phase,
    hinge: part.angle * smooth(phase / 0.65),
    coupled: !!charging && phase >= 0.65,
    insertion: smooth((phase - 0.65) / 0.35),
  }
}
