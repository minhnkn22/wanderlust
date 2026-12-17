// Outward facing bench centres in local metres. Y denotes the seat top.
const sides = [-1, 1]
export function plazaGardenSeats({ width, length }) {
  if (!(
    Number.isFinite(width) &&
    width >= 3.8 &&
    Number.isFinite(length) &&
    length >= 8
  ))
    throw new RangeError('A plaza garden needs at least 3.8 × 8 m')
  const rows = length >= 12 ? [0, -length * 0.3, length * 0.3] : [0]
  return sides.flatMap((side) =>
    rows.map((z) => ({
      x: side * (width * 0.5 - 0.3),
      y: 0.46,
      z,
      angle: (-side * Math.PI) / 2,
    })),
  )
}
