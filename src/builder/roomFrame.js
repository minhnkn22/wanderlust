// Positive u goes into a room. Positive v runs along its frontage.
// Quarter turns keep the collision rectangles axis aligned.
export function placed(room, u, v) {
  const c = Math.round(Math.cos(room.yaw)),
    s = Math.round(Math.sin(room.yaw))
  return { x: room.x + c * u + s * v, z: room.z - s * u + c * v }
}
export function dimensions(room, w, d) {
  return Math.abs(Math.sin(room.yaw)) > 0.5 ? { w: d, d: w } : { w, d }
}
export function roomPoint(room, x, z) {
  const c = Math.round(Math.cos(room.yaw)),
    s = Math.round(Math.sin(room.yaw))
  return [
    (x - room.x) * c - (z - room.z) * s,
    (z - room.z) * c + (x - room.x) * s,
  ]
}
