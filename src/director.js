// Travel time, not frame count, drives a continuous camera crane. In vehicle
// space only. Idle and slow traffic pull the boom back to the chase line.
export function composition(t, speed, side = 1) {
  const pace = Math.min(1, Math.max(0, speed / 16))
  const arc = (t * Math.PI) / 26
  const high = 0.5 - 0.5 * Math.cos(arc)
  const sweep = Math.sin(arc) * 0.88 + 0.28 * high
  return {
    pan: sweep * pace * side,
    tilt: 0.14 + pace * (0.36 * high - 0.09 * Math.sin(2 * arc)),
    radius: 7 + pace * (2 + 9 * high),
    fov: 43 - 6 * pace,
  }
}
