import { ramp } from './swell.js'

// The signed tide survey increases seaward. Use the same listener and
// horizontal camera right axis as the coffee machine and cliff mixes.
export function surveySound({ x, z }, yaw, roadAngle, weight, depth, deck) {
  if (weight <= 0.65) return null
  const offset = depth(x, z)
  // Two grid cells either side smooth the metre-quantised distance field.
  const dx = depth(x + 8, z) - depth(x - 8, z)
  const dz = depth(x, z + 8) - depth(x, z - 8)
  const span = Math.hypot(dx, dz)
  const pan = (dx * Math.cos(yaw) - dz * Math.sin(yaw)) / Math.max(span, 1)
  // Retain the road bearing at survey edges and on clipped offshore flats.
  const blend = ramp(0.65, 1, weight) * ramp(2, 12, span)
  return {
    distance: Math.max(0, -offset),
    seaPan: blend * pan - (1 - blend) * Math.cos(yaw - roadAngle),
    // Only the walkable deck can put the listener above the piling wash.
    wharf: deck ? ramp(-16, 16, offset) : 0,
  }
}
