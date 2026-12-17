// Malibu pier-local metres. +Z is seaward. Fitted to the playable deck and
// photo proportions, not surveyed building outlines. x, z, width, depth.
export const shore = [
  {
    id: 'farm',
    type: 'gable',
    x: -9,
    z: 8,
    width: 9,
    depth: 14,
    label: 'MALIBU FARM',
  },
  {
    id: 'cabana',
    type: 'shop',
    x: 9,
    z: 4.5,
    width: 9,
    depth: 7,
    label: 'California Dreaming',
  },
  { id: 'court', type: 'pergola', x: 9, z: 12, width: 9, depth: 8 },
]
export const offshore = [-1, 1].map((side) => ({
  id: side < 0 ? 'cafe' : 'tackle',
  type: 'pavilion',
  x: side * 9,
  z: 196,
  width: 10,
  depth: 17,
  counter: side < 0,
}))
export const entrance = {
  z: -2.3,
  half: 3.84,
  height: 3.52,
  text: ['MALIBU', 'SPORT FISHING PIER', 'LIVE BAIT & CHARTER BOATS'],
}
// Visible supports sit below the sign and inside the navigable deck.
export const gatePosts = [-1, 1].map((side) => ({
  x: side * entrance.half,
  z: entrance.z,
  width: 0.26,
  depth: 0.26,
}))
// A pair of picnic tops and patio heaters beyond the shore buildings.
export const picnic = [-1, 1].map((s) => ({
  x: s * 4.811,
  z: 19.01,
  width: 1.94,
  depth: 3.365,
}))
const solids = [...shore, ...offshore, ...gatePosts, ...picnic]
export function pierBlocked(x, z, r, items = solids) {
  return items.some(
    (a) =>
      Math.abs(x - a.x) < a.width * 0.5 + r + 0.21 &&
      Math.abs(z - a.z) < a.depth * 0.5 + r + 0.21,
  )
}
