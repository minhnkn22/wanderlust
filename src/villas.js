import { rand } from './geometry.js'

// Rotate the local frame in quarter turns. The road-facing wall changes,
// while the surveyed rectangle and its collision footprint stay fixed.
export function frontFrame(w, d, angle, roadAngle, side) {
  const turns = Math.round(
    (roadAngle - (side * Math.PI) / 2 - angle) / (Math.PI / 2),
  )
  return {
    w: turns % 2 ? d : w,
    d: turns % 2 ? w : d,
    a: angle + (turns * Math.PI) / 2,
  }
}
export function villa(
  walls,
  glass,
  m,
  garden,
  frame,
  x,
  y,
  z,
  levels,
  clearance,
) {
  const { w, d, a } = frame
  const c = Math.cos(a),
    s = Math.sin(a)
  const r = rand(Math.round(1139 * x + 257 * z))
  const variant = Math.floor(r() * 4)
  const point = (u, v, t) => [x + c * u + s * t, y + v, z + c * t - s * u]
  const add = (u, v, t, W, H, D, col, mat = walls) =>
    mat.box(...point(u, v, t), W, H, D, col, a)
  const stucco = [0xf5efde, 0xeae1d0, 0xfff6ea, 0xdec7a7][variant]
  const trim = variant === 1 ? 0x48433e : 0x22282b
  const stone = variant % 2 ? m.stone : m.coral
  const timber = variant === 0 ? 0xc9cece : 0xb6c3cc
  const half = w * 0.5,
    face = d * 0.5,
    height = levels * 3.21
  const setback = Math.min(1.62, d * 0.19)
  const wall = face - setback
  const pier = Math.min(w * 0.24, 3.32)
  const edge = variant < 2 ? 1 : -1
  const px = edge * (half - 0.5 * pier)
  // Recess the main volume behind the terraces. Keep the exterior stair
  // and all low walls within the footprint.
  add(0, -5, 0, w, 10.2, d, 0x928577)
  add(0, 0.05, 0, w, 0.25, d, 0xc1b4a3, m.concrete)
  add(0, height * 0.5, 0, w - 0.26, height, d - 2 * setback - 0.24, stucco)
  add(
    px,
    height * 0.5,
    face - 0.5 * setback - 0.04,
    pier,
    height + 0.48,
    setback + 0.34,
    0xf6e5d0,
    stone,
  )
  for (let j = 0; j < levels; j++) {
    const b = j * 3.21
    add(
      0,
      b + 0.13,
      0,
      w + 0.07,
      0.24,
      d + 0.12,
      j % 2 && variant === 1 ? trim : stucco,
    )
    add(
      -edge * pier * 0.5,
      b + 0.018,
      face - 0.55,
      w - pier,
      0.066,
      1.37,
      timber,
      m.cedar,
    )
    for (const dir of [1, -1]) {
      const front = dir === 1
      const span = w - (front ? pier : 0) - 0.51
      const center = front ? (-edge * pier) / 2 : 0
      const bays = Math.max(2, Math.ceil(span / 2.36))
      const size = span / bays
      const t = dir * wall
      add(center, b + 1.64, t, span, 2.71, 0.28, trim)
      for (let k = 0; k < bays; k++) {
        const u = center + size * (k + 0.5 - bays / 2)
        const door = front && !j && k === (edge > 0 ? bays - 1 : 0)
        if (door) {
          add(u, b + 1.6, t + 0.19, size - 0.11, 2.64, 0.13, timber, m.cedar)
          add(u - size * 0.31, b + 1.44, t + 0.3, 0.047, 1.22, 0.074, trim)
        } else {
          add(
            u,
            b + 1.67,
            t + dir * 0.166,
            size - 0.075,
            2.52,
            0.062,
            0xc0c9ca,
            glass,
          )
          if (front && j === 0 && variant === 2 && w > 11 && k >= bays - 2) {
            add(u, b + 1.52, t + 0.26, size, 2.42, 0.092, 0x979da1, m.cedar)
            for (let l = 1; l < 6; l++)
              add(u, b + 0.3 + l * 0.4, t + 0.312, size, 0.021, 0.02, trim)
          }
        }
      }
      if (!front) {
        if (j > 0) add(0, b + 0.78, -face, w, 0.98, 0.14, stucco)
        continue
      }
      // Deep return, cantilever, bronze lintel, warm recessed strip.
      add(
        -edge * (half - 0.13),
        b + 1.6,
        face - 0.5 * setback,
        0.25,
        3.21,
        setback,
        stucco,
      )
      add(center, b + 2.972, face - 0.28, span, 0.105, 0.111, trim)
      add(center, b + 2.921, face - 0.28, span * 0.93, 0.025, 0.066, 0xdb845f)
      const fin = variant === 2 || j === 0 ? -0.5 : 0.5
      const count = Math.max(3, Math.min(13, Math.floor(span / 1.4)))
      for (let n = 0; n < count; n++)
        add(
          center + edge * fin * (span - 0.25 - n * 0.346),
          b + 1.63,
          face - 0.19,
          0.093,
          2.86,
          0.27,
          timber,
          m.cedar,
        )
      if (j > 0) {
        const rail = variant === 1 || variant === 3
        if (rail) {
          for (let h of [0.51, 0.82, 1.2])
            add(center, b + h, face - 0.067, span, 0.038, 0.04, trim)
          const bars = Math.ceil(span / 1.52)
          for (let l = 0; l <= bars; l++)
            add(
              center + span * (l / bars - 0.5),
              b + 0.71,
              face - 0.067,
              0.037,
              1.05,
              0.044,
              trim,
            )
        } else {
          add(center, b + 0.53, face - 0.08, span, 0.62, 0.18, stucco)
          add(center, b + 1.18, face - 0.08, span, 0.049, 0.08, trim)
          for (let k = -1; k <= 1; k++)
            add(
              center + span * 0.49 * k,
              b + 0.97,
              face - 0.08,
              0.06,
              0.5,
              0.06,
              trim,
            )
        }
        const width = Math.min(span * 0.36, 3.4)
        const u = center - edge * fin * (span - width - 0.34)
        add(u, b + 0.56, face - 0.34, width, 0.65, 0.54, 0x968374, m.concrete)
        for (let i = -1; i <= 1; i++)
          garden.at(
            ...point(u + 0.29 * width * i, b + 0.77, face - 0.3),
            0.51 + r() * 0.58,
            0.83,
            4,
          )
        if (variant !== 1)
          garden.cascade(
            point(u, b + 0.91, face - 0.072),
            a,
            width,
            0.79,
            variant,
          )
      }
    }
    for (const dir of [-1, 1]) {
      const length = wall * 1.54
      add(dir * (half - 0.08), b + 1.69, 0, 0.23, 2.32, length + 0.1, trim)
      const count = Math.max(2, Math.ceil(length / 2.18))
      for (let i = 0; i < count; i++) {
        const t = length * ((i + 0.5) / count - 0.5)
        if ((i + variant) % 4 === 1)
          add(
            dir * half,
            b + 1.64,
            t,
            0.14,
            2.8,
            length / count,
            timber,
            m.cedar,
          )
        else
          add(
            dir * (half + 0.045),
            b + 1.68,
            t,
            0.051,
            2.17,
            length / count - 0.084,
            0xd9dcdd,
            glass,
          )
      }
      add(dir * half, b + 2.96, 0, 0.54, 0.128, length + 0.65, stucco)
    }
  }
  add(0, height, 0, w + 0.76, 0.31, d + 0.69, stucco)
  add(0, height + 0.205, 0, w + 0.84, 0.11, d + 0.78, trim)
  if (variant === 0 || variant === 3) {
    const span = Math.min(8, w * 0.58),
      cx = -edge * w * 0.12
    for (const l of [-1, 1]) {
      for (const n of [-1, 1])
        add(
          cx + l * span * 0.47,
          height + 1.4,
          face - 2.38 + n * 1.58,
          0.138,
          2.32,
          0.138,
          trim,
        )
      add(cx, height + 2.53, face - 2.38 + l * 1.58, span, 0.21, 0.14, trim)
    }
    for (let j = 0; j <= 14; j++)
      add(
        cx + span * (j / 14 - 0.5),
        height + 2.67,
        face - 2.38,
        0.11,
        0.16,
        3.98,
        timber,
        m.cedar,
      )
  } else {
    add(-px * 0.5, height + 0.52, 0, w * 0.49, 0.56, d * 0.6, stucco)
    add(px, height + 0.52, wall, pier * 0.42, 1.16, 1.08, 0xefede4, stone)
    add(px, height + 1.14, wall, pier * 0.48, 0.086, 1.15, trim)
  }
  if (clearance > 1.1) {
    // Keep planting away from the curb, stopped cars and through lanes.
    const t = face + 0.58
    for (let i = 0; i < Math.min(15, w * 0.66); i++) {
      const u = -edge * (half - 0.65 - 1.16 * i)
      if (Math.abs(u) > half - 0.4) continue
      garden.at(
        ...point(u, -0.62, t + r() * 0.24),
        0.81 + 1.57 * r(),
        0.64 + r() * 0.32,
        4,
      )
    }
    garden.at(...point(px, -0.56, face + 0.55), 1.62, 0.83, 4)
    garden.cascade(
      point(px, 1.03, face + 0.105),
      a,
      pier * 0.94,
      1.13,
      (variant + 1) % 3,
    )
  }
}
