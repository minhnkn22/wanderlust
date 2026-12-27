// Pier-local metres, +z out to sea. Geometry, seating and collision share
// these placements. Leave the middle of the promenade clear all the way out.
export const cafe = { x: -4, z: 196 }
export function serviceAisle({ x, z, side }, at) {
  const aisle = side * 2.75
  return [
    at(cafe.x + 0.89, cafe.z),
    at(aisle, cafe.z),
    at(aisle, z),
    at(x - side * 1.07, z),
  ]
}
export const tables = [-1, 1].flatMap((side) =>
  [182.9, 209, 216.8].map((z) => ({
    x: side * (z < 190 ? 10 : 7.45),
    z,
    side,
    // Which of its two seats can be reached. One has no room to sit down.
    seats: side > 0 && z === 209 ? [1] : [-1, 1],
  })),
)
export const benches = [208.6, 214, 219.4].map((z) => ({ x: -14.85, z }))
export function atStand(shop, x, z) {
  return x > shop.x - 2.35 && x < shop.x - 0.41 && Math.abs(z - shop.z) < 2.51
}
export function atWindow(x, z) {
  return x > cafe.x && x < cafe.x + 2 && Math.abs(z - cafe.z) < 2.24
}
export function furniture(x, z, r) {
  if (x < cafe.x + 0.36 + r && x > cafe.x - 1 && Math.abs(z - cafe.z) < 3 + r)
    return true
  if (
    [181, 207, 220].some(
      (v) => Math.hypot(Math.abs(x) - 13.85, z - v) < 0.104 + r,
    )
  )
    return true
  if (
    Math.abs(Math.abs(x) - 9) < 2.53 + r &&
    Math.abs(Math.abs(z - 196) - 8.93) < 0.25 + r
  )
    return true
  if (
    Math.abs(Math.abs(Math.abs(x) - 9) - 4.25) < 0.36 + r &&
    Math.abs(Math.abs(z - 196) - 9.12) < 0.36 + r
  )
    return true
  for (const a of tables) {
    const u = Math.abs(a.x - x),
      v = Math.abs(z - a.z)
    if ((u < 0.77 + r && v < 0.77 + r) || (u < 0.4 + r && v < 1.53 + r))
      return true
  }
  return benches.some(
    (a) => Math.abs(a.x - x) < 0.42 + r && Math.abs(a.z - z) < 1.28 + r,
  )
}
export function terraceSeat(x, z) {
  for (const a of benches)
    if (x > a.x + 0.4 && x < a.x + 1.67 && Math.abs(z - a.z) < 1.36)
      return {
        x: a.x,
        z: a.z + (z > a.z ? 0.61 : -0.61),
        angle: Math.PI / 2,
        cam: Math.PI / 2,
        sunset: true,
      }
  for (const a of tables)
    for (const sign of a.seats) {
      const row = a.z + sign * 1.12
      if (Math.hypot(x - a.x, z - row) < 1.22)
        return {
          x: a.x,
          z: row,
          angle: sign < 0 ? Math.PI : 0,
          cam: 1.48,
          table: a,
        }
    }
}
