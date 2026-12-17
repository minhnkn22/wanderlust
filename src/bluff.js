// A coastal road cut in district coordinates. The town is inland (+X),
// travel towards the bottom is north (-Z). Resolve alignment from map labels.
export function bluffProfile(spec, data) {
  if (!spec) return
  const {
    crest: [x, z],
    bottom: [bx, bz],
    rise,
    width,
    approachRun,
  } = spec
  const points = data.labels
    .filter(([name]) => name === spec.name)
    .flatMap(([, p]) =>
      Array.from({ length: p.length / 2 }, (_, i) => [p[2 * i], p[2 * i + 1]]),
    )
    .sort((a, b) => a[1] - b[1])
  if (
    points.length < 3 ||
    Math.hypot(points[0][0] - bx, points[0][1] - bz) > 3 ||
    Math.hypot(points.at(-1)[0] - x, points.at(-1)[1] - z) > 3
  )
    throw Error('Bluff survey mismatch')
  const clamp = (v) => Math.min(1, Math.max(0, v))
  const top = z + approachRun
  function center(v) {
    if (v >= z) return x
    for (let i = 1; i < points.length; i++) {
      const [a, b] = points[i - 1],
        [c, d] = points[i]
      if (d >= v && d > b) return a + (c - a) * clamp((v - b) / (d - b))
    }
    return x
  }
  const edge = (v) =>
    Math.min(x - 25, center(Math.min(z, v - 18)) - width / 2 - 6)
  const ramp = (t) =>
    t < 0.12
      ? (t * t) / 0.2112
      : t > 0.88
        ? 1 - (1 - t) ** 2 / 0.2112
        : (t - 0.06) / 0.88
  function height(u, v) {
    if (v >= top || v <= bz + 31 || u < bx - 40 || u > x + 350) return 0
    const north = ramp(clamp((v - bz - 31) / (z - 33 - bz - 31)))
    const south = ramp(clamp((top - v) / approachRun))
    const cliff = clamp((u - edge(v) + 13) / 13)
    return rise * cliff * Math.min(south, north, clamp((x + 350 - u) / 305))
  }
  const near = (l, r, a, b) =>
    l < x + 350 && r > bx - 40 && a < top && b > bz + 31
  return { center, edge, height, near, x, z, bx, bz, top, width }
}
