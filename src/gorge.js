import * as T from 'three'
import { Batch, rand } from './geometry.js'

// All shell, portal, lamp and liner sections are based on the same road rows.
// The scan texture belongs to the shared rock library, so no extra downloads.
export function tunnelBatch() {
  const crag = new Batch(),
    uv = [],
    bulbs = new Batch()
  const slice = (m, t, s, row, shrubs) => {
    const side = t.side,
      r = t.width / 2
    const frame = (d) => (u, h) => row(d)(u * side, h)
    const a = frame(s),
      b = frame(s + 6)
    const arc = (f, i, add = 0) =>
      f(
        r - (r + add) * Math.cos((i * Math.PI) / 24),
        t.spring + (r + add) * Math.sin((i * Math.PI) / 24),
      )
    const strip = (x, y, k, h, col) =>
      m.quad(a(x, y), a(k, h), b(k, h), b(x, y), col)
    const fade = Math.min(1, Math.min(s - t.start, t.end - s - 6) / 24)
    for (const u of [0, t.width]) {
      const sign = u === 0 ? 1 : -1
      strip(u, -0.35, u, t.spring, fade > 0.5 ? 0x5e5450 : 0x877b69)
      strip(
        u + sign * 0.035,
        0.28,
        u + sign * 0.035,
        1.91,
        fade > 0.5 ? 0x948372 : 0xb0a28f,
      )
      for (const y of [0.62, 0.98, 1.34, 1.7])
        strip(u + sign * 0.043, y, u + sign * 0.043, y + 0.018, 0x433a32)
      strip(u + sign * 0.16, -0.2, u + sign * 0.16, 0.24, 0x70685c)
      strip(u, 0.24, u + sign * 0.16, 0.24, 0xb6afa5)
      strip(u + sign * 0.1, 2.14, u + sign * 0.1, 2.21, 0x38342f)
      strip(u + sign * 0.11, 0.42, u + sign * 0.11, 0.49, 0xb99459)
      m.quad(
        a(u, 0.19),
        a(u, t.spring),
        a(u + sign * 0.05, t.spring),
        a(u + sign * 0.05, 0.19),
        0x413733,
      )
    }
    for (let i = 0; i < 24; i++) {
      const tint =
        i < 3 || i > 20 ? 0x625750 : i < 7 || i > 16 ? 0x483e3a : 0x312d2b
      m.quad(arc(a, i), arc(a, i + 1), arc(b, i + 1), arc(b, i), tint)
      const seam = frame(s + 0.062)
      m.quad(
        arc(a, i, -0.028),
        arc(a, i + 1, -0.028),
        arc(seam, i + 1, -0.028),
        arc(seam, i, -0.028),
        0x282320,
      )
    }
    // Fixed amber luminaires and conduit along the crown.
    for (const u of [r - 1.55, r + 1.55]) {
      const h = t.spring + Math.sqrt(u * (t.width - u)) - 0.13
      strip(u - 0.09, h, u + 0.09, h, 0x292723)
      const c = frame(s + 2.1),
        d = frame(s + 3.58)
      m.quad(
        c(u - 0.21, h - 0.11),
        d(u - 0.21, h - 0.11),
        d(u + 0.21, h - 0.11),
        c(u + 0.21, h - 0.11),
        0x181716,
      )
      bulbs.quad(
        c(u - 0.13, h - 0.14),
        d(u - 0.13, h - 0.14),
        d(u + 0.13, h - 0.14),
        c(u + 0.13, h - 0.14),
        0xffc778,
      )
      for (const f of [c, d])
        bulbs.quad(
          f(u - 0.13, h - 0.14),
          f(u + 0.13, h - 0.14),
          f(u + 0.13, h - 0.02),
          f(u - 0.13, h - 0.02),
          0xffac54,
        )
    }
    // Thin central wall with a battered base facing the uncovered carriageway.
    strip(-0.18, -0.2, -0.18, 7.74, 0x94836f)
    strip(6.37, 0.012, t.width, 0.012, 0x454449)
    strip(-0.31, -0.1, -0.18, 0.89, 0x716254)
    for (const h of [0.93, 2.1, 3.18, 4.25, 5.33, 6.41])
      strip(-0.19, h, -0.19, h + 0.048, 0x625448)
    // Connect the road cut to the uphill ground with a continuous striated apron.
    function section(d) {
      const f = frame(d),
        rng = rand(Math.imul(d - t.start + 23, 12519))
      const k = Math.min(1, (d - t.start) / 24, (t.end - d) / 24)
      const hill = 8 + 9 * k + 2.1 * Math.sin((d - t.start) / 13)
      const line = [
        [-0.18, 7.74],
        [0.25, 8],
        [1.3, 8.17 + 1.7 * k],
        [3.4, 8.4 + hill * 0.19],
        [4.2, 8.51 + hill * 0.36],
        [7, 8.4 + hill * 0.62],
        [10, 7.8 + hill * 0.84],
        [13, 5.9 + hill],
        [18, 7 + hill * 1.17],
        [24, 8.8 + hill * 1.32],
        [31, 12 + hill * 1.51],
        [42, 16 + hill * 1.49],
        [53, 17 + hill * 1.02],
        [65, 11 + hill * 0.86],
        [82, -10],
      ]
      return line.map(([u, y], i) => f(u, y + (i > 1 ? rng() * 1.7 : 0)))
    }
    const A = section(s),
      B = section(s + 6)
    for (const j of [3, 7, 10, 12]) {
      const [x, y, z] = A[j]
      if ((s / 6 + j) % 3) shrubs.at(x, y - 0.29, z, 1.7 + (j % 3), 0.75, 4)
    }
    function rock(v1, v2, v3, col) {
      crag.tri(v1, v2, v3, col)
      for (let j = crag.c.length - 9; j < crag.c.length; j++) crag.c[j] *= 1.54
      for (const [x, y, z] of [v1, v2, v3])
        uv.push((x + 0.41 * z - 0.37 * y) / 23, (y + 0.43 * x - 0.57 * z) / 19)
    }
    for (let i = 1; i < A.length; i++) {
      const c = i === 4 || i === 6 ? 0xefe0cc : 0xfffaf2
      rock(A[i - 1], B[i - 1], B[i], c)
      rock(A[i - 1], B[i], A[i], c)
    }
    for (const [d, dir, edge] of [
      [t.start, 1, A],
      [t.end, -1, B],
    ]) {
      if (dir === 1 ? s !== d : s + 6 !== d) continue
      const f = frame(d - dir * 0.054),
        face = frame(d - dir * 0.12)
      const panel = (u, h, x, y, col) =>
        m.quad(f(u, h), f(x, h), f(x, y), f(u, y), col)
      const top = 7.74
      // Weathered strata descend at different setbacks from the cut.
      // Keep the apron beyond the edge of the portal, clear of both lanes.
      const rng = rand(dir * 5907)
      const fill = f(t.width + 0.32, top)
      for (let j = 1; j <= 6; j++) rock(edge[j - 1], edge[j], fill, 0xfff7e9)
      let last = edge.slice(6)
      const offsets = [10, 13, 18, 24, 31, 42, 53, 65, 82]
      const h0 = f(0, 0)[1]
      for (let k = 1; k <= 10; k++) {
        const t0 = k / 10
        const line = offsets.map((u, j) => {
          const out =
            (1 - Math.exp(-j / 1.3)) *
            t0 *
            (u * 0.52 + 4 + 2.3 * Math.sin(j * 2.4) + rng() * 2)
          const v = frame(d - dir * out)(
            u + (j ? 1 : 0) * t0 * (3.1 + rng() * 2.2),
            (edge[j + 6][1] - h0) * (1 - t0) -
              3 * t0 +
              t0 * (1 - t0) * 4 * (rng() * 1.26 + Math.cos(k * 2.1)),
          )
          if (j > 0 && j < 7 && rng() < 0.24)
            shrubs.at(v[0], v[1] - 0.38, v[2], 1.45 + rng() * 2.55, 0.85, 4)
          return v
        })
        for (let j = 1; j < line.length; j++) {
          const col = k % 3 === 0 ? 0xe5ded1 : 0xfff7e9
          rock(last[j - 1], last[j], line[j], col)
          rock(last[j - 1], line[j], line[j - 1], col)
        }
        rock(last[0], line[0], fill, 0xf4ece1)
        last = line
      }
      rock(fill, last[0], f(t.width, -2), 0xf8ede2)
      panel(-0.18, -0.3, 0, t.spring, 0xc0a788)
      panel(t.width, -0.3, t.width + 3.2, t.spring, 0xc6ad87)
      panel(-0.18, t.spring, 0, top, 0xb7a080)
      panel(t.width, t.spring, t.width + 3.2, top, 0xbba282)
      for (let i = 0; i < 24; i++) {
        const x = (j) => r - r * Math.cos((j * Math.PI) / 24)
        m.quad(
          arc(f, i),
          arc(f, i + 1),
          f(x(i + 1), top),
          f(x(i), top),
          0xc5b08d,
        )
        const j = i + 0.971
        m.quad(
          arc(face, i),
          arc(face, j),
          arc(face, j, 0.43),
          arc(face, i, 0.43),
          [0xb29b7b, 0xd8bd95, 0xbfa682][i % 3],
        )
      }
      for (let h = 0.37; h < top; h += 0.65) {
        const w = Math.sqrt(
          Math.max(0, (r + 0.46) ** 2 - Math.max(0, h - t.spring) ** 2),
        )
        for (const [l, v] of [
          [-0.18, r - w],
          [r + w, t.width + 3.2],
        ])
          if (v > l)
            m.quad(
              face(l, h),
              face(v, h),
              face(v, h + 0.035),
              face(l, h + 0.035),
              0x736451,
            )
      }
      m.quad(
        face(-0.2, top - 0.15),
        face(t.width + 3.24, top - 0.15),
        face(t.width + 3.24, top + 0.08),
        face(-0.2, top + 0.08),
        0xe1c99f,
      )
      const plaque = frame(d - dir * 0.18)
      m.quad(
        plaque(r - 0.95, top - 0.9),
        plaque(r + 0.95, top - 0.9),
        plaque(r + 0.95, top - 0.52),
        plaque(r - 0.95, top - 0.52),
        0xf5af29,
      )
      for (const u of [0.49, t.width + 2.3]) {
        m.pole(
          face(u, top - 0.93),
          plaque(u, top - 0.93),
          0.15,
          0.15,
          0x342f27,
          8,
        )
      }
    }
  }
  return {
    slice,
    flush(group, stone, light) {
      if (!crag.p.length) return
      const mesh = crag.mesh(group, stone)
      mesh.geometry.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
      bulbs.mesh(group, light, false)
    },
  }
}
export const amber = new T.MeshBasicMaterial({
  side: T.DoubleSide,
  vertexColors: true,
  toneMapped: false,
})
