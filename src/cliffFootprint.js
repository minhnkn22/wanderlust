// Museum POI is the origin. +Z runs from the tower down the roof ridge,
// +X faces the front steps. Dimensions in metres, see lab/cliffLight.md.
export const lightPlan = {
  angle: Math.atan2(5, 7),
  tower: { x: -0.28, z: -3.72, w: 4.1, d: 4.1 },
  hall: { x: -0.21, z: 1.32, w: 6.7, d: 8.8 },
  mast: { x: 8.35, z: -5.6, w: 0.36, d: 0.36 },
  pedestal: 0.98,
}
const solid = [lightPlan.hall, lightPlan.tower, lightPlan.mast]
const c = Math.cos(lightPlan.angle),
  s = Math.sin(lightPlan.angle)
export function lightBlocked(site, x, z, r = 0) {
  const { light, statue } = site.points
  if (
    statue &&
    (x - statue[0]) ** 2 + (z - statue[1]) ** 2 < (lightPlan.pedestal + r) ** 2
  )
    return true
  if (!light) return false
  const a = x - light[0],
    b = z - light[1]
  if (Math.abs(a) + Math.abs(b) > 15 + 2 * r) return false
  const u = c * a - s * b,
    v = s * a + c * b
  return solid.some(
    (p) => Math.abs(u - p.x) < p.w / 2 + r && Math.abs(v - p.z) < p.d / 2 + r,
  )
}

// Mapped pedestrian paths, east/south metres from the museum POI. The
// short arm joins the front apron, the north mouths cross the sidewalk.
const west = [-26.72, -15.27],
  center = [1.91, -14.79],
  south = [12.41, 1.43]
export const pointWalks = [
  [
    [-44.37, -47.71],
    [-36.74, -31.49],
    west,
    [-26.72, -10.02],
    [-25.77, -6.68],
    [-20.52, 3.82],
    [-13.36, 9.54],
    [-6.2, 13.84],
    [-1.43, 14.31],
    [2.86, 12.41],
    [7.16, 6.2],
    south,
  ],
  [
    west,
    [-14.31, -12.41],
    [-8.59, -11.93],
    center,
    [13.84, -22.9],
    [26.24, -34.35],
    [25.77, -42.47],
    [23.38, -49.62],
  ],
  [
    center,
    south,
    [20.99, 6.68],
    [41.51, 11.45],
    [55.83, 19.09],
    [57.73, 18.61],
    [62.51, 11.93],
    [62.98, 7.16],
    [55.83, -10.02],
    [54.39, -16.7],
    [52.96, -31.01],
    [49.62, -43.42],
    [49.15, -50.58],
    [47, -58],
    [44, -66],
  ],
  [
    [5.22, -2.14],
    [8.67, -4.34],
  ],
]
