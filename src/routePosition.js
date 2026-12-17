// Reverses geodata/prepare.py and geodata/extract.py. Highway coordinates
// are integrated along the source line because metres/degree vary by latitude.
const rad = Math.PI / 180
export const compass = (x, z, rotation = 0) =>
  (((Math.atan2(x, -z) / rad - rotation) % 360) + 360) % 360
export function registrationAt(offsets, s) {
  if (!offsets.length || s < offsets[0][0] || s > offsets.at(-1)[0])
    return [0, 0]
  let i = 0,
    j = offsets.length - 1
  while (i + 1 < j) {
    const m = (i + j) >> 1
    if (offsets[m][0] <= s) i = m
    else j = m
  }
  const a = offsets[i],
    b = offsets[j],
    t = (s - a[0]) / (b[0] - a[0])
  return [a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t]
}
export function highwayProjection(points, tie, offsets = []) {
  const lat = (z) => tie[1] - z / 110980
  const scale = (z) => 111320 * Math.cos(lat(z) * rad)
  const lon = new Float64Array(points.length)
  lon[0] = tie[0]
  for (let k = 1; k < points.length; k++)
    lon[k] =
      lon[k - 1] + (points[k][0] - points[k - 1][0]) / scale(points[k][1])
  return ({ x, z, s }) => {
    let i = 0,
      j = points.length - 1
    while (i + 1 < j) {
      const m = (i + j) >> 1
      if (points[m][3] <= s) i = m
      else j = m
    }
    const a = points[i],
      b = points[j]
    const [dx, dz] = registrationAt(offsets, s)
    return { lat: lat(z + dz), lon: lon[i] + (x - a[0] + dx) / scale(b[1]) }
  }
}
export function streetProjection(geo, { x, z }) {
  const { tile, origin, rotation } = geo
  const angle = rotation * rad,
    c = Math.cos(angle),
    a = Math.sin(angle)
  const u = (tile[0] + origin[0] / 4096) / 16384
  const v = (tile[1] + origin[1] / 4096) / 16384
  const scale = geo.metresPerUnit
    ? 1 / (geo.metresPerUnit * 4096 * 16384)
    : Math.cosh(Math.PI * (1 - 2 * v)) / 40075016.69
  return {
    lon: (u + scale * (x * c + z * a)) * 360 - 180,
    lat:
      Math.atan(Math.sinh(Math.PI * (1 - 2 * (v + scale * (z * c - x * a))))) /
      rad,
  }
}
