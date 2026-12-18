// Metres in the district street frame. Source samples are decimetres.
// Smooth derivatives through cell boundaries so camera, feet and suspension
// see the same crest. Preserve the flat gateway and level indoor floors.
function blend(x, a, b) {
  const u = Math.min(1, Math.max(0, (x - a) / (b - a)))
  return u * u * (3 - 2 * u)
}
function cubic(row, i, u) {
  const a = row[Math.max(0, i - 1)],
    b = row[i],
    c = row[i + 1],
    d = row[Math.min(i + 2, row.length - 1)]
  return (
    b +
    0.5 *
      u *
      (c - a + u * (2 * a - 5 * b + 4 * c - d + u * (3 * (b - c) + d - a)))
  )
}
export function districtGrade({ grid, samples, rise, fade }, lots, roads = [], runs = []) {
  const [x0, z0, w, h, step] = grid
  if (
    !grid.every(Number.isFinite) ||
    !(step > 0 && w > 2 && h > 2) ||
    samples.length !== h ||
    !samples.every((row) => row.length === w && row.every(Number.isFinite)) ||
    ![...rise, ...fade].every(Number.isFinite) ||
    rise[0] < x0 ||
    rise[1] <= rise[0] ||
    fade[1] <= fade[0] ||
    fade[1] > z0 + (h - 1) * step
  )
    throw Error('Invalid district relief')
  const near = (l, u, top) => u > rise[0] && top < fade[1]
  const rows = new Float64Array(4)
  function surface(x, z) {
    if (!near(x, x, z)) return 0
    const u = Math.min(w - 1, Math.max(0, (x - x0) / step)),
      v = Math.min(h - 1, Math.max(0, (z - z0) / step))
    const i = Math.min(w - 2, Math.floor(u)),
      j = Math.min(h - 2, Math.floor(v))
    for (let k = 0; k < 4; k++)
      rows[k] = cubic(
        samples[Math.max(0, Math.min(h - 1, j + k - 1))],
        i,
        u - i,
      )
    return (
      0.1 *
      Math.max(0, cubic(rows, 1, v - j)) *
      blend(x, ...rise) *
      (1 - blend(z, ...fade))
    )
  }
  // Level true street junctions, ignoring way splits, overpasses and paths.
  // Skip adjacent nodes of divided streets to avoid competing transitions.
  const nodes = new Map(),
    bins = new Map()
  const bucket = (i, j) => i * 65536 + j
  for (const [width, path, , layer] of roads) {
    if (width < 7 || layer) continue
    for (let i = 0; i < path.length; i += 2) {
      const x = path[i],
        z = path[i + 1]
      if (!near(x, x, z) || x > x0 + (w - 1) * step || z < z0) continue
      const key = x + ',' + z
      if (!nodes.has(key)) nodes.set(key, { x, z, arms: 0 })
      nodes.get(key).arms += i === 0 || i === path.length - 2 ? 1 : 2
    }
  }
  const cell = (x, z) => bucket(Math.floor(x / 32), Math.floor(z / 32))
  for (const node of [...nodes.values()]
    .filter((n) => n.arms >= 3)
    .sort((a, b) => b.arms - a.arms || a.x - b.x || a.z - b.z)) {
    const { x, z } = node
    if (
      bins
        .get(cell(x, z))
        ?.some((q) => (q.x - x) ** 2 + (q.z - z) ** 2 < 32 ** 2)
    )
      continue
    node.y = surface(x, z)
    for (let i = Math.floor(x / 32) - 1; i <= Math.floor(x / 32) + 1; i++)
      for (let j = Math.floor(z / 32) - 1; j <= Math.floor(z / 32) + 1; j++) {
        const k = bucket(i, j)
        if (!bins.has(k)) bins.set(k, [])
        bins.get(k).push(node)
      }
  }
  // Reference the road axis, so levelling across the lanes does not cut
  // a dip into the longitudinal profile on a steep hillside.
  const datum = (v) => surface(v.x - (v.terrace?.axis ?? 0), v.z)
  const pads = lots
    .filter((v) => surface(v.x, v.z) > 0)
    .map((v) => ({ ...v.footprint, y: datum(v) }))
  // The surveyed surface with levelled junctions, before pads and streets.
  function level(x, z) {
    let y = surface(x, z)
    const nearby = bins.get(cell(x, z))
    if (nearby)
      for (const node of nearby) {
        const d2 = (node.x - x) ** 2 + (node.z - z) ** 2
        if (d2 < 24 * 24) {
          // Limit earthworks on severe hills. Ease back to the surveyed
          // surface over a full car length on either side of the crossing.
          const delta = node.y - y
          const correction = delta / (1 + (delta / 0.74) ** 4) ** 0.25
          y += correction * (1 - blend(Math.sqrt(d2), 4, 24))
        }
      }
    return y
  }
  // A lot keeps its authored grade about the centre and a level lobby.
  // A run without a grade spans its two end levels. An end that meets an
  // earlier street on the same axis takes that street's level, so
  // consecutive and facing runs form one continuous profile.
  const streets = []
  for (const v of [...lots.filter((v) => v.terrace), ...runs]) {
    const facing = v.facing ?? 1,
      axisX = v.x - facing * v.terrace.axis
    const s = { ...v.terrace, id: v.id, x: v.x, z: v.z, facing, axisX, bench: !v.run }
    if (Number.isFinite(s.grade)) s.base = surface(axisX, v.z)
    else {
      const [a, b] = [-1, 1].map((side) => {
        const t = v.z + side * s.span
        const met = streets.find(
          (q) =>
            Math.abs(q.axisX - axisX) < 1.5 &&
            t > q.z - q.span - 0.5 &&
            t < q.z + q.span + 0.5,
        )
        return met ? met.base + met.grade * (t - met.z) : level(axisX, t)
      })
      s.base = (a + b) / 2
      s.grade = (b - a) / (2 * s.span)
    }
    streets.push(s)
  }
  const benches = streets.filter((s) => s.bench)
  function height(x, z) {
    let y = level(x, z)
    for (const p of pads) {
      const edge = Math.max(Math.abs(x - p.x) - p.w, Math.abs(z - p.z) - p.d)
      if (edge < 23) y = p.y + (y - p.y) * blend(edge, 1, 23)
    }
    // Maintain the street's longitudinal grade through the whole frontage.
    // Bench the lobby behind the threshold, never the street in front.
    // Tapers first, then cores, so one run's extrapolation never tilts
    // the surface inside a neighbour's own length.
    // A lot's level lobby and threshold outrank any run across the street.
    const sheltered = benches.some(
      (q) => Math.abs(z - q.z) < q.span && (q.x - x) * q.facing < 1.1,
    )
    for (const core of [false, true])
      for (const s of streets) {
        if (sheltered && !s.bench) continue
        const u = (s.x - x) * s.facing,
          d = z - s.z,
          a = Math.abs(d)
        if (a >= s.span + 25 || u > 37 || u < -16 || a < s.span !== core) continue
        const influence =
          (1 - blend(a, s.span, s.span + 25)) *
          (1 - blend(u, 18, 37)) *
          blend(u, -16, -1)
        const outside = s.bench ? Math.max(blend(u, 0, 1.1), blend(a, 8, 11)) : 1
        y += (s.base + s.grade * d * outside - y) * influence
      }
    return y
  }
  return { near, height, grid, streets }
}
