// In the district frame. x decreases towards the street, d runs uphill
// along the frontage. Match the threshold to the level finished floor.
export function layTerrace(v, grade, roads, path, m) {
  const { curb, span, grade: slope } = v.terrace
  const base = grade.height(v.x, v.z)
  const at = (u, d, h) => [v.x - u, base + slope * d + h, v.z + d]
  function strip(batch, l, r, a, b, h) {
    batch.patch?.(a, b, l - (l + r) / 2, r - (l + r) / 2, r - l, 0)
    batch.quad(at(r, a, h), at(r, b, h), at(l, b, h), at(l, a, h), 0xffffff)
  }
  for (let d = -span; d < span; d++) {
    const b = Math.min(d + 1, span)
    strip(path, -0.04, curb, d, b, 0.113)
    strip(roads, curb, curb + 2.74, d, b, -0.024)
    m.quad(
      at(curb, d, -0.21),
      at(curb, b, -0.21),
      at(curb, b, 0.113),
      at(curb, d, 0.113),
      0xb5ab9d,
    )
    m.quad(
      at(curb - 0.17, d, 0.116),
      at(curb - 0.17, b, 0.116),
      at(curb, b, 0.116),
      at(curb, d, 0.116),
      0xe6dbce,
    )
  }
  for (const d of [...v.terrace.bays, v.parking[1] - v.z]) {
    for (const s of [-1, 1]) {
      const end = d + s * 2.69,
        u = curb + 2.48
      strip(m, u - 0.63, u, end - 0.036, end + 0.036, -0.012)
      strip(m, u - 0.064, u, end - 0.25, end + 0.25, -0.012)
    }
  }
}
