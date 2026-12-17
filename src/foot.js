// Distances in the vehicle's right/forward frame. Leave room for mirrors,
// a shoulder radius, and the extremities of the longest vehicle.
export function bodyAt(x, z, root, pad = 0.3) {
  const dx = x - root.position.x,
    dz = z - root.position.z
  if (Math.abs(dx) > 4 || Math.abs(dz) > 4) return false
  const a = root.rotation.y,
    c = Math.cos(a),
    s = Math.sin(a)
  const right = Math.abs(dx * c - dz * s) - 1.03
  const front = Math.abs(dx * s + dz * c) - 2.43
  return Math.max(0, right) ** 2 + Math.max(0, front) ** 2 < pad * pad
}
export function occupied(x, z, cars, pad) {
  return cars.some(({ root }) => root.visible && bodyAt(x, z, root, pad))
}
// Use the road coordinate for the early reaction, then a true oriented
// contact test at each physics substep for sudden crossings or lane changes.
export function yieldSpeed(gap, lateral, wet) {
  if (gap < 0 || Math.abs(lateral) > 1.79) return Infinity
  const space = Math.max(0, gap - 4.55)
  return Math.min(space * 1.65, Math.sqrt((11 - 3 * wet) * space))
}
export function steps() {
  let vx = 0,
    vz = 0
  return {
    stop() {
      vx = vz = 0
    },
    move(angle, f, s, speed, dt, air = false, vault = false) {
      const k = speed / Math.max(1, Math.hypot(f, s))
      const x = k * (s * Math.cos(angle) - f * Math.sin(angle))
      const z = k * (-f * Math.cos(angle) - s * Math.sin(angle))
      const alpha =
        1 -
        Math.exp(
          -(air ? (vault ? 9 : f || s ? 0.93 : 0.095) : f || s ? 14 : 19) * dt,
        )
      vx += (x - vx) * alpha
      vz += (z - vz) * alpha
      if (!f && !s && Math.hypot(vx, vz) < 0.024) vx = vz = 0
      return [vx * dt, vz * dt]
    },
  }
}
