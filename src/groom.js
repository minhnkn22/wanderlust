import * as T from 'three'
const { sin, cos, exp, PI, abs, max } = Math
const smooth = T.MathUtils.smoothstep
// +Z forward, metres relative to the neck. Both root mesh and ribbons
// sample this same surface. Preserve uninterrupted coverage at the part.
export function scalp(a, t, style, lift = 0) {
  const c = cos(a),
    s = sin(a),
    side = abs(a)
  const front = smooth(c, 0.1, 0.84)
  const long = style === 4 || style === 1 || style === 5
  const part = long ? -0.065 : 0.4
  const crest = exp(-(((a - part) * 8) ** 2)) * t
  const temple = 0.21 * exp(-(((side - 1.16) * 6.5) ** 2))
  const nape = 0.71 * smooth(side, 1.55, 2.68)
  const line =
    (long ? 1.055 : style === 6 ? 1.19 : 1.132) +
    0.11 * (1 - c) +
    0.032 * cos(6 * a + 0.3) -
    0.078 * crest
  const b =
    t * (line + (1.466 - line) * smooth(side, 0.49, 1.23) + temple + nape)
  const sweep = sin(PI * t) * front
  const full = style === 6 ? -0.005 : long ? 0.004 : 0.008
  const body = lift + full * (1 - 0.76 * t) + sweep * (0.006 - 0.006 * crest)
  const x =
    (0.085 + body) * s * sin(b) * (1 + 0.17 * max(0, cos(b))) -
    (long ? 0.002 : 0.009) * (1 - t) ** 2
  const y = 0.117 + (0.128 + body) * cos(b) + sweep * 0.006
  const z =
    -0.009 +
    (0.119 + body) * c * sin(b) +
    0.009 * front -
    0.009 * front * smooth(t, 0.8, 1.08) +
    (long ? 0 : 0.037) * smooth(b, 1.62, 2.23) * smooth(side, 1.65, 2.4)
  return [x, y, z]
}
export function groom(style) {
  const n = 128,
    m = 28,
    pos = [],
    color = [],
    index = []
  for (let j = 0; j <= m; j++)
    for (let i = 0; i <= n; i++) {
      const a = ((i / n) * 2 - 1) * PI,
        t = j / m,
        v = 0.62 + 0.085 * cos(43 * a - 9 * t)
      pos.push(...scalp(a, t, style))
      color.push(v, v, v)
      const k = pos.length / 3 - 1
      if (i && j) index.push(k - n - 2, k - 1, k, k - n - 2, k, k - n - 1)
    }
  return { pos, color, index }
}
