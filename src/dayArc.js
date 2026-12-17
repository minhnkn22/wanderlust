// Equinox, local solar time. East, up, south. A district's map rotates in
// the east/south plane when its local -Z axis follows a street.
const rad = Math.PI / 180
export function sunPosition(out, hour, latitude = 0, rotation = 0) {
  const h = ((hour - 12) * Math.PI) / 12
  const lat = latitude * rad,
    a = rotation * rad
  const east = -Math.sin(h),
    south = Math.cos(h) * Math.sin(lat)
  out.x = east * Math.cos(a) - south * Math.sin(a)
  out.y = Math.cos(lat) * Math.cos(h)
  out.z = east * Math.sin(a) + south * Math.cos(a)
  return out
}

const ease = (x) => {
  const f = Math.min(1, Math.max(0, x))
  return f * f * (3 - 2 * f)
}
// Interpolate first, then compare all four bands, just as the sky shader
// sees them. The first and last pixel meet on the north meridian.
export function horizonSampler({ stride, angles, rows }, bytes, divisor = 385) {
  if (
    !(angles > 1 && rows > 1 && stride > 0 && divisor > 0) ||
    bytes.length !== angles * rows * 4
  )
    throw Error('Invalid skyline')
  return (s, azimuth) => {
    const u = angles * (0.5 + azimuth / (2 * Math.PI))
    const i = Math.floor(u - 0.5),
      t = u - 0.5 - i
    const v = Math.min(rows - 1, Math.max(0, s / stride))
    const j = Math.min(rows - 2, Math.floor(v)),
      f = v - j
    const k = ((i % angles) + angles) % angles
    const lo = (j * angles + k) * 4,
      hi = (j * angles + ((k + 1) % angles)) * 4
    const row = angles * 4
    let angle = 0
    for (let b = 0; b < 4; b++) {
      const x = lo + b,
        y = hi + b
      const m = bytes[x] + (bytes[y] - bytes[x]) * t
      const n = bytes[x + row] + (bytes[y + row] - bytes[x + row]) * t
      angle = Math.max(angle, (m + (n - m) * f) / divisor)
    }
    return angle
  }
}
// Feather at low elevation for the DEM's 200 m sampling interval. A clear
// sea horizon leaves the actual solar disc in charge of dawn and dusk.
export function ridgeLight(sun, angle) {
  const elevation = Math.asin(Math.min(1, Math.max(-1, sun.y)))
  return (
    1 - ease(angle / 0.038) * (1 - ease((elevation - angle + 0.036) / 0.068))
  )
}
