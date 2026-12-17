import { planting } from './coastBands.js'
import { rand } from './geometry.js'

export function vergeBanks(band, s, a, b, shrubs, clear, minimum = 7.12) {
  for (const side of [-1, 1]) {
    if (!clear(side)) continue
    const r = rand(Math.imul(s + side, 747796405))
    planting(band, s, side, r, (w, t, h, tint, type) => {
      w += side * (minimum - 7.12)
      const A = a(w, -0.15),
        B = b(w, -0.15)
      shrubs.at(
        A[0] + (B[0] - A[0]) * t,
        A[1] + (B[1] - A[1]) * t,
        A[2] + (B[2] - A[2]) * t,
        h,
        tint,
        type,
      )
    })
  }
}

// Replace the beam only on existing protected spans. Identical datum,
// centre and crest so the road, pedestrian vault and gaps still agree.
const profile = [
  [-6.49, -0.18],
  [-6.49, 0.09],
  [-6.59, 0.29],
  [-6.63, 0.743],
  [-6.65, 0.77],
  [-6.82, 0.77],
  [-6.845, 0.743],
  [-6.89, 0.29],
  [-7.01, 0.08],
  [-7.01, -0.18],
]
const colors = [
  0x746d60, 0xa29782, 0xbfb6a4, 0xd3cbbc, 0xe4dfd2, 0xc7c0ad, 0xb0a896,
  0x978d78, 0x736c62,
]
export function pouredRail(m, a, b, s, angle) {
  const anchor = (t, i) => {
    const A = a(...profile[i]),
      B = b(...profile[i])
    return A.map((q, j) => q + t * (B[j] - q))
  }
  for (let j = 0; j < profile.length - 1; j++) {
    const i = j + 1
    m.quad(
      anchor(0, j),
      anchor(0, i),
      anchor(0.994, i),
      anchor(0.994, j),
      colors[j],
    )
    m.quad(
      anchor(0.994, j),
      anchor(0.994, i),
      anchor(1, i),
      anchor(1, j),
      0x726a59,
    )
  }
  for (const t of [0, 1]) {
    for (let i = 0; i < 4; i++)
      m.quad(
        anchor(t, i),
        anchor(t, i + 1),
        anchor(t, 8 - i),
        anchor(t, 9 - i),
        0x918d81,
      )
  }
  if (s % 18 === 0) {
    const [x, y, z] = a(-6.73, 0.8)
    m.box(x, y, z, 0.122, 0.087, 0.08, 0x403e39, angle)
    m.box(x, y + 0.005, z, 0.094, 0.061, 0.09, 0xffc24a, angle)
  }
}
