// Each curb shares an approach interval with the existing lane painter.
// No wider than a normal gutter. A silver edge catches light over the lip.
export function curb(m, { a, side, u, end, red, drain, pole, from }) {
  const { point, width, c, s } = a
  const angle = Math.atan2(-s, c)
  const p = (d, y, v) => {
    const t = point(d, side * (width * 0.5 + v))
    return [t.x, y, t.z]
  }
  const strip = (lo, hi, x, y, z, t, color) =>
    m.quad(p(lo, y, x), p(hi, y, x), p(hi, t, z), p(lo, t, z), color)
  strip(u, end, -0.188, -0.012, 0.025, -0.012, 0x817d74)
  strip(u, end, 0.024, -0.012, 0.046, 0.048, 0x857c74)
  strip(u, end, 0.046, 0.048, 0.076, 0.061, 0xded3bb)
  strip(u, end, 0.076, 0.061, 0.219, 0.061, 0xbeb6a9)
  strip(u, end, 0.219, 0.061, 0.238, -0.039, 0x8b8276)
  if (red) {
    const span = Math.min(3.4, (end - u) * 0.6)
    const start = drain ? u : end - span
    strip(start, start + span, 0.011, -0.015, 0.045, 0.064, 0x983330)
    strip(start, start + span, 0.045, 0.064, 0.219, 0.064, 0xb44234)
  }
  if (drain) {
    const v = u + 1.43
    strip(v, v + 0.83, -0.366, -0.002, 0.015, -0.002, 0x2c3232)
    for (let k = 0; k < 8; k++)
      strip(
        v + 0.028 + k * 0.104,
        v + 0.067 + k * 0.104,
        -0.355,
        0.002,
        0.014,
        0.002,
        0x686662,
      )
  }
  if (!pole) return
  const pt = (x, y, v) => {
    const t = point(pole.u + x, pole.offset + v)
    return [t.x, y, t.z]
  }
  const dark = 0x3c3d37
  const bar = (x, y, v, w, h, d, col) =>
    m.box(...pt(x, y, v), w, h, d, col, angle)
  m.pole(pt(0, -0.091, 0), pt(0, 9.33, 0), 0.162, 0.111, 0x725136, 7)
  for (const y of [0.37, 1.61, 5.04, 6.75, 8.32])
    bar(0, y, 0, 0.269, 0.064, 0.269, dark)
  bar(0, 8.76, 0, 0.16, 0.19, 2.32, 0x71523e)
  for (const k of [-1, 1]) {
    m.pole(pt(0, 8.05, 0), pt(0, 8.72, k * 0.82), 0.024, 0.027, dark, 4)
    bar(0, 8.948, k * 0.915, 0.101, 0.24, 0.101, 0x3e5152)
  }
  if (pole.transformer) {
    m.pole(pt(0, 7.13, 0.379), pt(0, 7.85, 0.379), 0.233, 0.233, 0x88918c, 9)
    m.pole(pt(0, 7.84, 0.379), pt(0, 7.92, 0.379), 0.261, 0.261, 0x414e4a, 9)
    bar(0, 7.989, 0.379, 0.085, 0.224, 0.09, dark)
  }
  if (!from) return
  for (const [v, h, sag] of [
    [-0.915, 9.05, 0.55],
    [0.915, 9.05, 0.55],
    [0, 6.74, 0.62],
  ]) {
    const lead = (i, dy) => {
      const t = i / 7
      return pt((1 - t) * (from.u - pole.u), h + dy - 4 * sag * t * (1 - t), v)
    }
    for (let i = 0; i < 7; i++) {
      m.quad(
        lead(i, 0),
        lead(i, 0.035),
        lead(i + 1, 0.035),
        lead(i + 1, 0),
        0x313335,
      )
    }
  }
}
