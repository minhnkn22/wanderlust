// Working in the same oriented frame as the facade keeps rails, carved
// transoms and the connection to the street stable across block reloads.
export function gallery(m, pt, l, r, y, trim, accent) {
  if (y < 2.57 || r - l < 2.4) return
  const slab = (a, b, d, A, B, e, tone) =>
    m.quad(pt(a, b, d), pt(A, b, d), pt(A, B, e), pt(a, B, e), tone)
  const depth = 1.16,
    steel = 0x343531
  slab(l, y, 0, r, y, depth, trim)
  slab(l, y - 0.157, depth, r, y, depth, trim)
  slab(l, y - 0.157, 0.03, r, y - 0.157, depth, 0x8b7563)
  slab(l, y + 0.11, depth, r, y + 0.157, depth, steel)
  slab(l, y + 0.91, depth, r, y + 0.973, depth, steel)
  for (const x of [l, r]) {
    m.quad(
      pt(x, y - 0.157, 0),
      pt(x, y - 0.157, depth),
      pt(x, y, depth),
      pt(x, y, 0),
      trim,
    )
    for (const Y of [y + 0.13, y + 0.94])
      m.quad(
        pt(x, Y, depth),
        pt(x, Y + 0.05, depth),
        pt(x, Y + 0.05, 0),
        pt(x, Y, 0),
        steel,
      )
    for (let j = 1; j <= 4; j++) {
      const t = (j * depth) / 4
      m.quad(
        pt(x, y, t - 0.024),
        pt(x, y + 0.94, t - 0.024),
        pt(x, y + 0.94, t + 0.024),
        pt(x, y, t + 0.024),
        steel,
      )
    }
  }
  const n = Math.min(45, Math.ceil((r - l) / 0.19))
  for (let k = 0; k <= n; k++) {
    const x = l + ((r - l) * k) / n
    const a = k % 6 === 0 ? 0.033 : 0.018
    slab(x - a, y + 0.016, depth, x + a, y + 0.936, depth, steel)
  }
  slab(l, y - 0.21, depth - 0.16, r, y - 0.156, depth - 0.16, accent)
}

export function footpath(m, point, entry, d) {
  if (d < 1.1 || d > 15) return
  const n = Math.ceil(d / 1.32)
  for (let j = 0; j < n; j++) {
    const a = 0.41 + ((d - 0.41) * j) / n,
      b = 0.395 + ((d - 0.41) * (j + 1)) / n
    m.quad(
      point(entry - 0.667, -0.022, a),
      point(entry + 0.667, -0.022, a),
      point(entry + 0.667, -0.022, b),
      point(entry - 0.667, -0.022, b),
      j % 3 ? 0xbab2a2 : 0xc9c3b5,
    )
  }
}
