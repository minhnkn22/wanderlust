// Construct the road verge from the adjacent land use. Do not put furniture
// into the service and junction openings that the caller has reserved.
export function edgeType(code, area) {
  if (area === 'urban' && ![1, 4, 7, 8, 10].includes(code)) return 'street'
  if (code === 4 || (area === 'farm' && ![5, 6, 7, 8].includes(code)))
    return 'field'
  if (area === 'ranch' && [0, 1, 3].includes(code)) return 'pasture'
  return null
}
export function furnishEdge(
  m,
  a,
  b,
  side,
  profile,
  s,
  angle,
  shrubs,
  r,
  clear = true,
) {
  const A = (u, h) => a(side * u, h),
    B = (u, h) => b(side * u, h)
  const strip = (u, v, y, col) =>
    m.quad(A(u, y), A(v, y), B(v, y), B(u, y), col)
  if (profile === 'street') {
    strip(6.28, 6.88, -0.026, 0x898780)
    m.quad(
      A(6.87, -0.12),
      B(6.87, -0.12),
      B(6.87, 0.094),
      A(6.87, 0.094),
      0x99968c,
    )
    strip(6.87, 7.09, 0.094, 0xc6c4b4)
    strip(7.09, 11.6, 0.086, s % 24 === 0 ? 0xb9b6aa : 0xc6bfb1)
    strip(11.6, 18, -0.055, 0x817e79)
    for (const x of [8.78, 10.58]) strip(x, x + 0.028, 0.091, 0x877d72)
    if (clear && s % 18 === 0)
      shrubs.at(
        ...A(10.24, -0.38),
        5.8 + r() * 3,
        0.82 + r() * 0.24,
        Math.floor(r() * 3),
      )
    if (clear && s % 48 === (side < 0 ? 24 : 0)) {
      m.pole(A(7.54, 0.1), A(7.54, 7.3), 0.135, 0.073, 0x555a5a)
      m.pole(A(7.54, 7.26), A(6.64, 8.16), 0.076, 0.058, 0x70767a)
      m.pole(A(6.64, 8.16), A(4.65, 8.16), 0.062, 0.045, 0x737777)
      m.box(...A(4.56, 8.14), 0.99, 0.143, 0.39, 0x373c42, angle)
      m.box(...A(4.56, 8.05), 0.88, 0.05, 0.33, 0xe5deca, angle)
    }
    return
  }
  if (profile === 'field' || profile === 'pasture') {
    const u = profile === 'field' ? 15.5 : 17.7
    m.box(
      ...A(u, 0.47),
      0.145,
      1.51,
      0.14,
      s % 42 === 0 ? 0x685342 : 0x90806a,
      angle,
    )
    for (const h of [0.37, 0.72, 1.09])
      m.pole(A(u, h), B(u, h), 0.016, 0.016, 0x726451, 3)
    // Planting follows mapped parcels in fields.js. This fence marks the shoulder.
  }
}

// Shoulder infill follows six-metre intervals and the adjacent surveyed
// cover. Keep asphalt continuous through the sector boundaries.
export function verge(
  m,
  a,
  b,
  side,
  profile,
  code,
  area,
  s,
  shrubs,
  r,
  stream,
  freeway,
  clear = true,
) {
  const A = (u, h) => a(u * side, h),
    B = (u, h) => b(u * side, h)
  const bed = (l, h, y, tone) =>
    m.quad(A(l, y), B(l, y), B(h, y), A(h, y), tone)
  if (freeway) {
    bed(6.36, 7.43, -0.036, 0x555459)
    bed(7.43, 7.62, -0.05, 0x898178)
    if (s % 24 === 0) m.box(...A(6.14, 0.023), 0.088, 0.033, 0.14, 0xffeebe)
  }
  if (profile === 'street') {
    const drain = (s + side * 18) % 54 === 0
    if (drain) {
      m.quad(
        A(6.42, -0.009),
        A(6.81, -0.009),
        B(6.81, -0.009).map((x, i) => x * 0.13 + A(6.81, -0.009)[i] * 0.87),
        B(6.42, -0.009).map((x, i) => x * 0.13 + A(6.42, -0.009)[i] * 0.87),
        0x373a3b,
      )
      for (let j = 0; j < 8; j++) {
        const point = (u, t) => A(u, 0).map((x, i) => x + (B(u, 0)[i] - x) * t)
        m.quad(
          point(6.43, j * 0.017),
          point(6.8, j * 0.017),
          point(6.8, j * 0.017 + 0.006),
          point(6.43, j * 0.017 + 0.006),
          0x787b77,
        )
      }
    }
    if (clear && s % 18 === 0) {
      const well = (u, t) =>
        A(u, 0.101).map((x, i) => x + (B(u, 0.101)[i] - x) * t)
      m.quad(
        well(9.44, -0.14),
        well(11.07, -0.14),
        well(11.07, 0.14),
        well(9.44, 0.14),
        0x64503b,
      )
    }
    return
  }
  if ([5, 6, 7, 8, 9].includes(code)) return
  const forest = code === 1 || area === 'wood'
  const rushes = code === 10 || stream > 0.15
  const patch = Math.sin(0.08 * s + side * 2) + Math.cos(0.11 * s)
  const count = Math.floor(
    (3 + 2.7 * r() + patch) * (rushes ? 2.1 : forest ? 1.55 : 1),
  )
  const base = freeway ? 8.18 : 7.15
  const pos = (u, y, t) => A(u, y).map((x, i) => x + (B(u, y)[i] - x) * t)
  const mid = 0.16 + 0.68 * r()
  for (let j = 0; j < count; j++) {
    const u = base + r() * 4.2
    const ht = 0.25 + r() ** 2 * (rushes ? 0.94 : 0.48)
    shrubs.at(
      ...pos(u, -0.24, mid + (r() - 0.5) * 0.32),
      ht,
      0.66 + 0.6 * r(),
      5,
    )
  }
  if (profile === 'field' || profile === 'pasture') return
  if (rushes || forest || (freeway && area === 'urban')) {
    if (r() < (forest ? 0.83 : rushes ? 0.64 : 0.33))
      shrubs.at(
        ...pos(12.4 + 4.9 * r(), -0.77, 0.5),
        forest ? 8 + r() * 8 : 4.5 + r() * 5,
        0.66 + r() * 0.31,
        Math.floor(r() * 4),
      )
  }
}

// The post stops below the face. Tessellate yellow and black edge to edge:
// millimetre offsets disappear in float32 at long distances from the origin.
export function chevron(m, row, angle, side) {
  const [x, y, z] = row(7.36 * side, 0)
  const base = y + 1.58
  const c = Math.cos(angle),
    s = Math.sin(angle)
  m.box(x, y + 0.42, z, 0.096, 1.48, 0.096, 0x736b55, angle)
  const pt = (w, h, d) => [x + c * w + s * d, base + h, z - s * w + c * d]
  const corners = [
    [-0.35, -0.46],
    [0.35, -0.46],
    [0.35, 0.46],
    [-0.35, 0.46],
  ]
  for (let i = 0; i < 4; i++) {
    const a = corners[i],
      b = corners[(i + 1) % 4]
    m.quad(
      pt(...a, -0.036),
      pt(...b, -0.036),
      pt(...b, 0.036),
      pt(...a, 0.036),
      0x3e4141,
    )
  }
  for (const dir of [-1, 1]) {
    const point = (w, h) => pt(w * side, h, dir * 0.036)
    for (const k of [-1, 1]) {
      const half = (l, r, u, v, color) => {
        const points = [
          point(l, 0),
          point(r, 0),
          point(v, k * 0.46),
          point(u, k * 0.46),
        ]
        if (k * side !== dir) points.reverse()
        m.quad(...points, color)
      }
      half(-0.35, -0.31, -0.35, 0.086, 0xf7bc16)
      half(-0.31, -0.066, 0.086, 0.318, 0x171818)
      half(-0.066, 0.35, 0.318, 0.35, 0xf7bc16)
    }
  }
}

// Two-sided reflective lugs. Face normals are set by the road tangent,
// including over reverse curves and grade changes.
export function stud(m, row, angle, x, amber = false) {
  const point = (u, h, v) => {
    const p = row(x + u, h)
    return [p[0] + Math.sin(angle) * v, p[1], p[2] + Math.cos(angle) * v]
  }
  const tone = amber ? 0xe2a436 : 0xd8d4c3
  m.quad(
    point(-0.052, 0.029, -0.033),
    point(0.052, 0.029, -0.033),
    point(0.052, 0.029, 0.033),
    point(-0.052, 0.029, 0.033),
    tone,
  )
  for (const dir of [-1, 1])
    m.quad(
      point(-0.056, 0.004, dir * 0.071),
      point(0.056, 0.004, dir * 0.071),
      point(0.052, 0.029, dir * 0.033),
      point(-0.052, 0.029, dir * 0.033),
      amber ? 0xffcb42 : 0xfff5cf,
    )
}

export function delineator(m, row, angle, side, wood) {
  const [x, y, z] = row(6.93 * side, 0)
  const box = (h, w, height, d, tint) =>
    m.box(x, y + h, z, w, height, d, tint, angle)
  box(0.377, 0.119, 1.19, 0.082, wood ? 0xbdb6a4 : 0xe2e0d4)
  box(0.795, 0.125, 0.137, 0.093, 0x404445)
  box(0.837, 0.085, 0.052, 0.104, 0xfcba44)
  box(0.918, 0.122, 0.044, 0.092, 0xf4edda)
}
