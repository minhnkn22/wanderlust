import * as T from 'three'
import { rand } from './geometry.js'
import { groom, scalp } from './groom.js'
// Rooted tapered ribbons with elliptical ridges. Generate only on first use.
const cache = new Map()
export function locks(style) {
  if (cache.has(style)) return cache.get(style)
  const rnd = rand(159 + style),
    { pos, color, index } = groom(style)
  const { cos, sin, PI, abs, exp } = Math,
    smooth = T.MathUtils.smoothstep
  const long = style === 4 || style === 1 || style === 5
  const part = long ? -0.065 : 0.4
  function ribbon(rows, shade, point) {
    for (let j = 0; j <= rows; j++)
      for (let k = -1; k <= 1; k++) {
        const t = j / rows
        pos.push(...point(t, k))
        const light =
          shade * (1 - 0.24 * abs(k)) * (0.72 + 0.31 * sin(t * 2.68))
        color.push(light, light, light)
        const h = pos.length / 3 - 1
        if (k > -1 && j) index.push(h - 4, h - 1, h, h - 4, h, h - 3)
      }
  }
  for (let i = 0; i < 370; i++) {
    const fine = i >= 170
    const a = PI * (2 * (fine ? (i - 170) / 200 : i / 170) - 1)
    const side = a < part ? -1 : 1,
      front = 1 - smooth(abs(a), 0.56, 1.75)
    const width = fine ? 0.009 : 0.043,
      phase = rnd() * 6.28,
      height = 0.001 + rnd() * 0.006
    const end =
      0.95 + rnd() * 0.095 + (fine && front ? 0.022 * sin(11 * a) * front : 0)
    ribbon(16, 0.78 + rnd() * 0.76, (u, k) => {
      const t = u * end,
        swing = sin(t * PI)
      const angle =
        a +
        (width * k + 0.016 * sin(u * 5 + phase)) * (1 - 0.97 * u ** 6) -
        front * swing * (long ? 0.22 * side : style === 6 ? 0.25 : 0.58)
      return scalp(
        angle,
        t,
        style,
        (height + 0.0016 * (1 - k * k)) * sin(2.56 * t),
      )
    })
  }
  // Sweep across the brow from a defined root. Independent contours at
  // the temple keep the fringe clear of the sockets during facial animation.
  if (style === 2 || long)
    for (const sign of [-1, 1])
      for (let i = 0; i < 108; i++) {
        const big = sign < 0 && !long,
          v = i / 108,
          wispy = i % 4 === 0
        const shade = 0.8 + rnd() * 0.95,
          depth = 0.004 * rnd(),
          bend = 0.02 * rnd()
        ribbon(19, shade, (t, k) => {
          const f = v + k * (wispy ? 0.003 : 0.014) * (1 - t ** 5)
          const a =
            part + sign * (t * (big ? 1.57 : long ? 1.21 : 0.91) + 0.04 * f)
          const b =
            (0.97 - 0.43 * f) * (1 - t) +
            t * (0.85 + 0.115 * f + bend) +
            sin(PI * t) *
              (big
                ? 0.196 + 0.034 * sin(19 * f) + (wispy ? 0.052 : 0)
                : long
                  ? -0.033
                  : 0.04)
          return scalp(
            a,
            b,
            style,
            (0.003 +
              depth +
              (0.008 - 0.006 * f) * sin(t * PI) +
              0.0016 * (1 - k * k)) *
              (1 - t ** 4),
          )
        })
      }
  if (long)
    for (let i = 0; i < 310; i++) {
      const sign = i % 2 === 0 ? 1 : -1,
        v = (i >> 1) / 155
      const a = sign * (0.88 + v * (PI - 0.87)),
        wave = rnd() * PI * 2
      const length = style === 1 ? 0.146 : style === 5 ? 0.25 : 0.385
      const end = length * (0.89 + 0.14 * rnd() - 0.085 * (1 - v) ** 2)
      const wide = i % 3 === 0 ? 0.008 : 0.041,
        radius = 0.005 + rnd() * 0.011
      ribbon(24, 0.62 + rnd() * 1.06, (t, k) => {
        const u = t * 1.18,
          fall = smooth(u, 0.09, 1.3),
          angle =
            a +
            wide * k * (1 - 0.98 * t ** 5) +
            sign * (0.041 * sin(t * 4 + v * 7) + 0.29 * t)
        const [x, y, z] = scalp(
          angle,
          0.31 + 0.51 * smooth(u, 0, 0.42),
          style,
          (radius + 0.0017 * (1 - k * k)) * smooth(u, 0, 0.26),
        )
        const s = smooth(u, 0.09, 0.38)
        const loose =
          (style === 5 ? 0.015 : 0.005) * sin(t * 10 + v * 13 + wave * 0.24) * s
        const drape = smooth(t, 0.27, 0.72)
        return [
          x + sign * (s * 0.013 + loose + drape * (0.022 - 0.022 * v)),
          y + (0.103 - y) * s - end * fall,
          z + loose - 0.012 * s - drape * (v < 0.115 ? -0.06 : 0.032),
        ]
      })
    }
  const g = new T.BufferGeometry()
  g.setAttribute('position', new T.Float32BufferAttribute(pos, 3))
  g.setAttribute('color', new T.Float32BufferAttribute(color, 3))
  g.setIndex(index)
  g.computeVertexNormals()
  cache.set(style, g)
  return g
}
