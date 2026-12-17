// Two-level fishing port promenade. Shop depths are signed, measured from the counter.
import * as T from 'three'
import { Batch, rand, tau } from './geometry.js'
import { sign } from './world.js'
import { sealMeshes } from './inletKit.js'
import { carouselPose } from './pierVisit.js'
const cream = 0xffefcb,
  ink = 0x163343,
  teal = 0x124344,
  wood = 0x80553e,
  ash = 0x503931,
  brass = 0xd8993f,
  bulb = 0xffdb89,
  red = 0xb52a30
function lattice(m, x, y, z, w, angle = 0) {
  const c = Math.cos(angle),
    s = Math.sin(angle)
  for (const dy of [0.1, 1]) m.box(x, y + dy, z, w, 0.107, 0.13, wood, angle)
  const n = Math.ceil(w / 0.24)
  for (let i = 0; i <= n; i++) {
    const u = w * (i / n - 0.5),
      d = i % 8 ? 0.048 : 0.115
    m.box(x + c * u, y + 0.551, z - s * u, d, 1.03, d, ash, angle)
  }
}
function wharfHouse(group, m, lit, s, idx) {
  const { x, z, trim, width: w, depth: d, vendor, name } = s
  const f = -Math.sign(d),
    out = (u) => z + f * u,
    face = f > 0 ? 0 : Math.PI
  const top = 7.45 + (idx % 3) * 0.52,
    ridge = top + 2 + (idx % 2),
    roof = idx % 3 === 1 ? 0x52545a : 0x434852
  const post = idx % 2 ? cream : ash
  const half = w / 2
  m.box(x, top / 2, z + d / 2 - f * 0.58, w, top, Math.abs(d) - 1.16, trim)
  const peak = (u) => [x, ridge, u]
  for (const end of [out(-0.45), z + d])
    m.tri([x - half, top, end], [x + half, top, end], peak(end), trim)
  for (const side of [-1, 1]) {
    const a = x + side * (half + 0.25)
    m.quad(
      peak(out(0.35)),
      [a, top - 0.12, out(0.35)],
      [a, top - 0.12, z + d],
      peak(z + d),
      roof,
    )
    m.pole(peak(out(0.35)), [a, top - 0.12, out(0.35)], 0.126, 0.126, cream, 4)
    m.box(a, top - 0.12, z + d / 2, 0.16, 0.22, Math.abs(d) + 0.75, cream)
  }
  // Lap siding, deep window bays, upper arcade and sun shades
  for (let y = 4.21; y < top; y += 0.234)
    m.box(x, y, out(-1.145), w, 0.021, 0.04, 0x624b40)
  m.box(x, 1.72, out(-1.04), w, 3.42, 0.28, ash)
  for (const y of [0.4, 3.53, 4.15, top - 0.17])
    m.box(x, y, out(-0.84), w + 0.13, 0.27, 0.34, post)
  // Doors facing the side courts have their own return elevation.
  for (const side of [-1, 1]) {
    const end = x + side * (half + 0.037),
      center = z + d / 2
    for (const y of [1.96, 5.79]) {
      for (let k = -2; k <= 2; k++) {
        const a = center + k * d * 0.16
        m.box(end, y, a, 0.13, 2.46, Math.abs(d) * 0.137, cream)
        m.box(
          end + 0.08 * side,
          y,
          a,
          0.11,
          2.21,
          Math.abs(d) * 0.12,
          y < 4 ? 0x233a43 : 0x51717e,
        )
        m.box(end + 0.146 * side, y, a, 0.04, 2.21, 0.064, post)
        m.box(
          end + 0.146 * side,
          y + 0.48,
          a,
          0.04,
          0.052,
          Math.abs(d) * 0.12,
          post,
        )
      }
    }
    m.box(end, 3.85, center, 0.62, 0.29, Math.abs(d), wood)
    m.box(end, 0.41, center, 0.23, 0.63, Math.abs(d), ash)
  }
  const n = Math.floor(w / 3.25),
    bay = w / n
  for (let j = 0; j < n; j++) {
    const a = x - half + bay * (j + 0.5)
    for (const level of [0, 1]) {
      const y = level ? 5.72 : 1.86,
        h = level ? 2.2 : 2.55,
        b = bay - (level ? 0.65 : 0.34)
      m.box(a, y, out(-0.88), b + 0.19, h + 0.19, 0.18, level ? cream : wood)
      m.box(
        a,
        y,
        out(-0.756),
        b,
        h,
        0.092,
        level ? [0x416474, 0x263e4c, 0x5b808c][(j + idx) % 3] : 0x162631,
      )
      m.box(a, y + 0.43, out(-0.678), b, 0.061, 0.07, level ? cream : wood)
      m.box(a, y, out(-0.674), 0.066, h, 0.066, level ? cream : wood)
      m.box(a, y - h / 2, out(-0.72), b + 0.34, 0.13, 0.41, post)
      if (!level) {
        lit.box(a, y + 0.86, out(-0.66), b * 0.64, 0.065, 0.045, bulb)
        if (Math.abs(x - a) > 2 || !vendor) {
          m.box(a, 1.03, out(-0.493), b, 0.11, 0.55, wood)
          const pattern = (idx + j) % 3
          for (let i = -2; i <= 2; i++) {
            const u = a + i * b * 0.17,
              h = 0.27 + 0.19 * Math.cos(i * 11 + j * 1.7),
              tone = [red, brass, 0x5f8681, cream, 0x284352][
                (idx + j + i + 2) % 5
              ]
            if (pattern === 0) {
              m.box(u, 1.1 + h * 0.5, out(-0.54), b * 0.118, h, 0.19, tone)
              m.box(u, 1.25 + h, out(-0.54), b * 0.081, 0.21, 0.17, cream)
            } else if (pattern === 1) {
              m.pole(
                [u, 1.11, out(-0.51)],
                [u, 1.24 + h, out(-0.51)],
                0.128,
                0.076,
                tone,
                6,
              )
              m.pole(
                [u, 1.24 + h, out(-0.51)],
                [u, 1.36 + h, out(-0.51)],
                0.087,
                0.044,
                brass,
                6,
              )
            } else if (i % 2 === 0) {
              m.box(u, 1.52, out(-0.53), 0.47, 0.81, 0.09, tone)
              m.box(u, 1.59, out(-0.473), 0.324, 0.443, 0.028, cream)
            }
          }
        }
      }
    }
    if (vendor && Math.abs(a - bay * 0.5 - x) < 3.07) continue
    m.box(a - bay * 0.5, 1.95, out(0.91), 0.21, 3.9, 0.23, wood)
    for (const k of [-1, 1])
      m.pole(
        [a - bay * 0.5, 2.94, out(0.91)],
        [a - bay * 0.5 + k * 0.91, 3.85, out(0.91)],
        0.1,
        0.1,
        ash,
        4,
      )
  }
  m.box(x, 3.87, out(0.05), w + 0.17, 0.27, 2.63, ash)
  lattice(m, x, 4, out(1.28), w)
  m.box(x, 3.62, out(0.49), w, 0.2, 2.4, wood)
  const aw = vendor ? 7.9 : w * 0.46
  for (let i = 0; i < 19; i++) {
    const a = x + aw * (i / 19 - 0.5),
      b = a + aw / 19 + 0.003,
      shade = i % 2 ? cream : trim
    m.quad(
      [a, 3.36, out(-0.64)],
      [b, 3.36, out(-0.64)],
      [b, 2.85, out(1.65)],
      [a, 2.85, out(1.65)],
      shade,
    )
    m.box((a + b) / 2, 2.77, out(1.65), aw / 19, 0.18, 0.036, shade)
  }
  const color = vendor ? (idx % 2 ? '#882324' : '#006561') : '#173744'
  sign(
    group,
    name,
    x,
    3.68,
    out(1.8),
    Math.min(w * 0.63, Math.max(5.1, name.length * 0.56)),
    0.89,
    color,
    '#fff1cb',
    face,
  )
  // Bay-facing and street-facing projecting blades
  const blade = x - half + 1.33
  m.box(blade, 4.18, out(2.33), 0.091, 0.094, 2.3, ink)
  for (const angle of [-1, 1])
    sign(
      group,
      name,
      blade + 0.04 * angle,
      3.48,
      out(2.48),
      2.16,
      0.67,
      color,
      '#ffe8bd',
      (angle * Math.PI) / 2,
    )
  if (!vendor) return
  m.box(x, 1.92, out(-1.03), 5.7, 2.74, 0.84, 0x472a1f)
  m.box(x, 0.481, out(-0.29), 6.33, 0.936, 0.64, trim)
  m.box(x, 0.98, out(-0.13), 6.58, 0.136, 0.86, cream)
  m.box(x, 0.721, out(0.042), 5.92, 0.048, 0.04, brass)
  sign(
    group,
    vendor.menu[0].name.toUpperCase(),
    x,
    2.51,
    out(1.58),
    4.85,
    0.45,
    '#302724',
    '#ffeecf',
    face,
  )
  for (const side of [-1, 1]) {
    const a = x + side * 2.15
    for (let k = 0; k < 3; k++) {
      const h = 1.108 + k * 0.317
      m.box(a, h, out(-0.14), 1.78, 0.05, 0.64, wood)
      lit.box(a, h + 0.262, out(-0.32), 1.65, 0.027, 0.047, bulb)
      for (let j = -2; j <= 2; j++) {
        const u = a + j * 0.333
        m.pole(
          [u, h + 0.018, out(-0.09)],
          [u, h + 0.123, out(-0.09)],
          0.144,
          0.126,
          0xba5e24,
          10,
        )
        m.pole(
          [u, h + 0.123, out(-0.09)],
          [u, h + 0.174, out(-0.09)],
          0.126,
          vendor.id === 'minis' ? 0.044 : 0.01,
          0xecad5e,
          10,
        )
      }
    }
    for (const du of [-0.89, 0.89])
      m.box(a + du, 1.5, out(0.183), 0.036, 0.92, 0.035, brass)
  }
}
function lantern(group, m, lit, x, z, flag) {
  m.pole([x, 0, z], [x, 3.9, z], 0.089, 0.052, teal)
  m.pole([x, 0, z], [x, 0.59, z], 0.208, 0.113, teal)
  m.pole([x, 3.86, z], [x, 4.05, z], 0.082, 0.24, brass)
  lit.pole([x, 4.05, z], [x, 4.55, z], 0.23, 0.295, 0xffeeaf, 8)
  m.pole([x, 4.55, z], [x, 4.83, z], 0.37, 0.04, teal)
  if (flag) {
    m.box(x, 3.63, z + 0.56, 0.05, 0.052, 1.22, teal)
    for (const a of [-1, 1])
      sign(
        group,
        flag,
        x + a * 0.015,
        3.01,
        z + 0.642,
        1.05,
        1.14,
        '#123779',
        '#fff4e6',
        (a * Math.PI) / 2,
      )
  }
}
function flowers(m, x, z, seed) {
  m.pole([x, 0, z], [x, 0.58, z], 0.39, 0.524, wood, 10)
  for (const y of [0.125, 0.49])
    m.pole(
      [x, y, z],
      [x, y + 0.04, z],
      0.41 + y * 0.224,
      0.423 + y * 0.224,
      ink,
      10,
    )
  m.pole([x, 0.56, z], [x, 0.68, z], 0.504, 0.025, 0x304c26)
  for (let i = 0; i < 19; i++) {
    const a = i * 2.4,
      r = 0.44 * Math.sqrt(i / 19),
      u = x + r * Math.cos(a),
      v = z + r * Math.sin(a),
      h = 0.73 + 0.34 * seed()
    m.pole([x, 0.56, z], [u, h, v], 0.061, 0.021, 0x446524, 4)
    m.pole(
      [u, h, v],
      [u, h + 0.13, v],
      0.049,
      0.068,
      [0xfaaa14, 0xed353f, 0xf47188, cream][i % 4],
      5,
    )
  }
}
function concourse(group, m, lit, site, spec) {
  const seed = rand(392)
  // Split at intervals so the GPU can discard the shops behind the visitor.
  const parts = new Map()
  site.stands.forEach((s, i) => {
    const key = Math.floor(s.x / 57)
    if (!parts.has(key)) parts.set(key, new Batch())
    wharfHouse(group, parts.get(key), lit, s, i)
    const f = -Math.sign(s.depth),
      x = s.x + s.width * 0.323,
      z = s.z + f * 2.91
    if (site.walks.some((p) => Math.hypot(p.x - x, p.z - z) < 3)) return
    lantern(group, m, lit, x, z, i % 2 ? '39' : null)
    flowers(m, x, z, seed)
    site.block(x, z, 0.91, 0.91)
  })
  for (const part of parts.values()) part.mesh(group)
  for (const [x, z, d] of spec.bridges) {
    m.box(x, 3.85, z, 3.6, 0.362, d, wood)
    for (const k of [-1, 1]) {
      lattice(m, x + k * 1.74, 4, z, d, Math.PI / 2)
      sign(
        group,
        k > 0 ? 'CAROUSEL   •   SEA LIONS' : 'EMBARCADERO    ↑',
        x + k * 1.88,
        3.91,
        z,
        5.35,
        0.69,
        '#0a3463',
        '#fff7da',
        (k * Math.PI) / 2,
      )
      for (const side of [-1, 1]) {
        for (let j = 0; j < 9; j++) {
          const u = z + side * (3.52 + 0.44 * j),
            v = x + k * 1.91
          m.box(v, 4.12, u, 0.48, 0.33, 0.47, wood)
          m.pole([v, 4.22, u], [v, 4.52, u], 0.33, 0.24, 0x335229, 6)
          for (let a = -1; a <= 1; a++)
            m.pole(
              [v + 0.186 * k, 4.46, u + a * 0.13],
              [v + 0.289 * k, 4.61 + seed() * 0.21, u + a * 0.13],
              0.063,
              0.098,
              a ? 0xef4260 : 0xffce52,
              5,
            )
        }
      }
      m.box(x + k * 1.7, 3.63, z, 0.23, 0.38, d, ash)
      for (let i = -8; i <= 8; i++)
        lit.box(x + k * 1.79, 3.38, z + i * 0.97, 0.115, 0.09, 0.13, bulb)
    }
  }
  const [x, z] = spec.lanes[0]
  for (const f of [-1, 1]) {
    m.box(x, 2.83, z + f * 6, 0.69, 5.68, 0.69, teal)
    m.box(x, 5.8, z + f * 6, 0.99, 0.33, 0.99, brass)
    site.block(x, z + f * 6, 0.7, 0.7)
  }
  m.box(x, 4.92, z, 0.53, 0.63, 12.4, teal)
  for (const f of [-1, 1])
    sign(
      group,
      spec.name.toUpperCase(),
      x + f * 0.31,
      5.16,
      z,
      7.65,
      1.79,
      '#0e3462',
      '#fff7de',
      (f * Math.PI) / 2,
    )
}
// Horses are grouped by phase so a whole ring can rise and fall in two draws.
function merryGoRound(parent, lights, site) {
  const w = site.w,
    r = w.radius
  const ring = new T.Group(),
    m = new Batch(),
    lit = new Batch(),
    herd = [new Batch(), new Batch()]
  ring.position.set(w.x, 0, w.z)
  parent.add(ring)
  const pt = (a, d, h) => [d * Math.cos(a), h, -d * Math.sin(a)]
  const axis = (y, h, a, b, color) =>
    m.pole([0, y, 0], [0, h, 0], a, b, color, 48)
  const tiers = [0.29, w.height - 1.57],
    peak = tiers[1] + 2.82
  axis(0.03, peak, 1.82, 1.82, red)
  for (const level of tiers) {
    axis(level - 0.21, level, r, r, brass)
    axis(level, level + 0.02, r, 0.001, wood)
    axis(level + 0.03, level + 0.17, 1.95, 1.95, brass)
    for (let i = 0; i < 32; i++) {
      const a = (i * tau) / 32,
        b = ((i + 1) * tau) / 32
      const u = (f, h) => pt(a + (f * tau) / 32, r, h + level)
      if (level > 1 || (i > 1 && i < 30)) {
        for (const dy of [0.18, 0.84])
          m.pole(u(0, dy), u(1, dy), 0.035, 0.035, brass, 5)
        m.pole(u(0, 0), u(0, 0.85), 0.045, 0.04, cream)
      }
      if (i % 2) continue
      const d = r - 1.35
      // +u along direction of travel. A short cant to the neck and bent forelegs.
      const at = (u, h, v = 0) => [
        d * Math.cos(a) - u * Math.sin(a) + v * Math.cos(a),
        level + h,
        -d * Math.sin(a) - u * Math.cos(a) - v * Math.sin(a),
      ]
      const coat = [cream, 0x913e25, 0xe3b464, 0x494450][(i / 2) % 4],
        accent = [red, 0x147481, 0x264480][(i / 2) % 3]
      const horse = herd[(i / 2) % 2]
      const taper = (from, to, ra, rb, c) =>
        horse.pole(at(...from), at(...to), ra, rb, c)
      m.pole(at(0, 0), at(0, 2.85), 0.038, 0.04, brass)
      taper([-0.65, 0.84], [-0.32, 0.91], 0.065, 0.269, coat)
      taper([-0.32, 0.91], [0.35, 0.97], 0.269, 0.235, coat)
      taper([0.32, 0.92], [0.54, 1.47], 0.227, 0.13, coat)
      taper([0.48, 1.48], [0.86, 1.28], 0.145, 0.092, coat)
      taper([0.87, 1.28], [0.89, 1.27], 0.093, 0.004, ash)
      taper([0.25, 1.06], [0.46, 1.57], 0.126, 0.068, brass)
      taper([-0.44, 0.98], [-0.89, 0.512], 0.121, 0.026, brass)
      taper([-0.22, 1.04], [0.16, 1.06], 0.206, 0.17, accent)
      for (const f of [-1, 1]) {
        taper(
          [0.48, 1.52, f * 0.066],
          [0.47, 1.72, f * 0.087],
          0.055,
          0.006,
          coat,
        )
        taper(
          [0.64, 1.44, f * 0.105],
          [0.64, 1.44, f * 0.14],
          0.029,
          0.007,
          ink,
        )
        taper(
          [-0.19, 0.87, f * 0.219],
          [0.12, 0.89, f * 0.219],
          0.127,
          0.11,
          accent,
        )
        for (const k of [-1, 1]) {
          const knee = [
            k * 0.47 + 0.081 * f,
            k > 0 ? 0.66 + 0.13 * f : 0.58,
            f * 0.13,
          ]
          const foot = [
            k * 0.44 - 0.111,
            k > 0 ? 0.38 + 0.13 * f : 0.213,
            f * 0.16,
          ]
          taper([k * 0.326, 0.933, f * 0.116], knee, 0.121, 0.061, coat)
          taper(knee, foot, 0.061, 0.041, coat)
          taper(
            foot,
            [foot[0] + 0.061, foot[1] - 0.091, foot[2]],
            0.052,
            0.067,
            ash,
          )
        }
      }
    }
  }
  for (let i = 0; i < 48; i++) {
    const a = (i * tau) / 48,
      b = ((i + 1) * tau) / 48
    const shade = i % 2 ? cream : i % 4 ? red : 0x1a5a91
    m.quad(
      pt(a, r + 0.33, peak + 0.54),
      pt(b, r + 0.33, peak + 0.54),
      pt(b, 0.42, peak + 2.64),
      pt(a, 0.42, peak + 2.64),
      shade,
    )
    m.pole(
      pt(a, r + 0.32, peak + 0.55),
      pt(a, 0.42, peak + 2.66),
      0.042,
      0.041,
      brass,
      5,
    )
    const base = peak - 0.08 - 0.26 * Math.sin((Math.PI * (i % 4)) / 4),
      end = peak - 0.08 - 0.26 * Math.sin((Math.PI * ((i + 1) % 4)) / 4)
    m.quad(
      pt(a, r + 0.29, peak + 0.54),
      pt(b, r + 0.29, peak + 0.54),
      pt(b, r + 0.29, end),
      pt(a, r + 0.29, base),
      i % 4 === 0 ? brass : 0x922026,
    )
    for (let j = 0; j < 3; j++) {
      const c = a + ((b - a) * j) / 3
      for (const h of [
        peak + 0.46,
        base + 0.11 + ((end - base) * j) / 3,
        tiers[1] - 0.092,
      ]) {
        const d = h < peak - 1 ? r : r + 0.29
        lit.pole(pt(c, d, h), pt(c, d + 0.111, h), 0.067, 0.009, bulb, 6)
      }
    }
    if (i % 4 === 0) {
      const line = (h) => pt(a, r - 0.34, h)
      m.pole(line(0), line(peak + 0.5), 0.12, 0.11, red)
      for (let h = 0.45; h < peak - 0.25; h += 0.204)
        lit.pole(pt(a, r - 0.223, h), pt(a, r - 0.145, h), 0.052, 0.02, bulb, 5)
    }
  }
  axis(peak + 0.48, peak + 0.5, 0.001, r + 0.33, 0xe1a457)
  axis(peak + 2.54, peak + 3.29, 0.55, 0.014, brass)
  m.tri(
    [0, peak + 3.22, 0],
    [0, peak + 3.83, 0],
    [1.28, peak + 3.54, 0.22],
    red,
  )
  axis(peak + 3.22, peak + 3.9, 0.04, 0.04, brass)
  // Curved marquee with a band of alternating inset panels.
  for (let i = 0; i < 16; i++) {
    const a = (tau * i) / 16
    for (const h of [1.45, 4.29]) {
      m.pole(pt(a, 1.88, h - 1.1), pt(a, 1.88, h + 1.1), 0.083, 0.083, brass)
      const q = a + tau / 32
      m.box(
        ...pt(q, 1.826, h),
        0.57,
        1.73,
        0.083,
        i % 2 ? teal : 0x235988,
        q + Math.PI / 2,
      )
      for (const dy of [-0.87, 0.87])
        m.box(...pt(q, 1.86, h + dy), 0.63, 0.053, 0.07, cream, q + Math.PI / 2)
    }
  }
  const gate = new Batch()
  for (const side of [-1, 1]) {
    const a = side * 0.51
    const foot = pt(a, r + 0.66, 0),
      high = pt(a, r + 0.66, 3.18)
    gate.pole(foot, high, 0.131, 0.098, teal)
    gate.pole(high, pt(a, r + 0.66, 3.51), 0.22, 0.037, bulb)
  }
  gate.mesh(parent).position.copy(ring.position)
  sign(
    parent,
    'SAN FRANCISCO   •   CAROUSEL',
    w.x + r + 0.38,
    3.18,
    w.z,
    6.16,
    0.73,
    '#972125',
    '#ffe59b',
    Math.PI / 2,
  )
  m.mesh(ring)
  const lamps = lit.mesh(ring, lights.clone(), false)
  const groups = herd.map((q) => q.mesh(ring))
  return (t, hour, ride) => {
    const phase = carouselPose(w, ride?.id === w.id ? ride.age : t)
    ring.rotation.y = phase.a
    groups[0].position.y = phase.y - w.height
    groups[1].position.y = -groups[0].position.y
    lamps.material.color.setScalar(hour > 17.6 || hour < 7 ? 3 : 1.45)
  }
}
// Recover float centrelines from the small mapped dock rectangles, preserving their skew.
function haulOut(group, m, lit, spec, polys) {
  const {
    center: [x, z],
    edge: [a, b],
  } = spec.colony
  const dx = b[0] - a[0],
    dz = b[1] - a[1],
    len = Math.hypot(dx, dz),
    angle = Math.atan2(-dz, dx)
  for (const y of [0.29, 0.63, 1.04])
    m.box(
      a[0] + dx * 0.5,
      y,
      a[1] + dz * 0.5,
      len,
      y > 1 ? 0.12 : 0.065,
      0.126,
      y > 1 ? wood : ash,
      angle,
    )
  for (let j = 0; j <= 16; j++) {
    const u = a[0] + (dx * j) / 16,
      v = a[1] + (dz * j) / 16
    m.box(u, 0.57, v, 0.17, 1.11, 0.17, ash, angle)
    if (j === 5 || j === 13) lantern(group, m, lit, u, v, null)
  }
  const seed = rand(371),
    animals = []
  for (const p of polys) {
    if (p.length !== 10) continue
    const cx = (p[0] + p[4]) * 0.5,
      cz = (p[1] + p[5]) * 0.5
    if (Math.hypot(cx - x, cz - z) > 29) continue
    let i = Math.hypot(p[2] - p[0], p[3] - p[1]) > 4 ? 0 : 2
    const u = p[i + 2] - p[i],
      v = p[i + 3] - p[i + 1],
      w = Math.hypot(u, v),
      y = 0.158 + seed() * 0.068,
      theta = Math.atan2(-v, u)
    if (w < 4.2 || w > 7) continue
    const c = u / w,
      s = -v / w
    m.box(cx, y - 0.115, cz, w, 0.21, 3.04, ash, theta)
    for (let j = -7; j <= 7; j++) {
      m.box(
        cx + j * 0.2 * s,
        y,
        cz + j * 0.2 * c,
        w,
        0.033,
        0.195,
        [0x9c8063, 0xb69a80, 0xa4846d][Math.floor(seed() * 3)],
        theta,
      )
    }
    if (seed() < 0.22) continue
    for (let j = -2; j <= 2; j++) {
      if (seed() < 0.39) continue
      const a = j * 0.974 + seed() * 0.21,
        b = seed() * 0.55 - 0.275
      animals.push([
        cx + a * c + b * s,
        y + 0.033,
        cz - a * s + b * c,
        theta + (seed() < 0.5 ? Math.PI : 0) + seed() * 0.72 - 0.36,
        1.03 + 0.61 * seed(),
      ])
    }
  }
  const { head, body } = sealMeshes(true),
    face = new T.Object3D(),
    trunk = new T.Object3D()
  const [heads, bodies] = [head, body].map((q) => {
    const inst = new T.InstancedMesh(q.geometry, q.material, animals.length)
    inst.boundingSphere = new T.Sphere(new T.Vector3(x, 1, z), 33)
    inst.instanceMatrix.setUsage(T.DynamicDrawUsage)
    group.add(inst)
    return inst
  })
  face.position.set(0, 0.657, 0.59)
  face.scale.setScalar(1.14)
  animals.forEach((_, i) => {
    const coat = new T.Color(
      [0xa78870, 0xe5bc83, 0x765948, 0x997252, 0x6e6460][i % 5],
    )
    bodies.setColorAt(i, coat)
    heads.setColorAt(i, coat)
  })
  let next = 0
  return (p, t, low) => {
    const d = Math.hypot(p.x - x, p.z - z)
    heads.visible = bodies.visible = d < (low ? 70 : 96)
    heads.count = bodies.count = Math.ceil(animals.length * (low ? 0.58 : 1))
    if (!heads.visible || (t < next && next - t < 0.2)) return
    next = t + (d > 64 || low ? 0.094 : 0.033)
    animals.forEach(([u, h, v, theta, size], i) => {
      if (i >= heads.count) return
      const a = t + i * 1.341
      trunk.position.set(u, h, v)
      trunk.rotation.y = theta
      trunk.scale.set(
        size,
        size * (i % 3 ? 0.81 : 1.1) * (1 + 0.028 * Math.sin(a * 1.42)),
        size,
      )
      trunk.updateMatrix()
      bodies.setMatrixAt(i, trunk.matrix)
      face.rotation.set(
        0.15 + 0.32 * Math.sin(a * 1.2),
        0.61 * Math.sin(a * 0.7),
        0.09 * Math.sin(a),
      )
      face.updateMatrix()
      face.matrix.premultiply(trunk.matrix)
      heads.setMatrixAt(i, face.matrix)
    })
    heads.instanceMatrix.needsUpdate = bodies.instanceMatrix.needsUpdate = true
  }
}
export function harbor(group, m, lit, lamp, site, spec, platforms) {
  concourse(group, m, lit, site, spec)
  const rotate = merryGoRound(group, lamp, site)
  const bask = haulOut(group, m, lit, spec, platforms)
  let nextBark = 0,
    nextSong = 0
  return (p, time, hour, ride, low, cue) => {
    rotate(time, hour, ride)
    bask(p, time, low)
    const d = Math.hypot(
      p.x - spec.colony.center[0],
      p.z - spec.colony.center[1],
    )
    if (d < 68 && time >= nextBark) {
      cue?.('sea-lion', Math.min(1, (68 - d) / 39))
      nextBark = time + 4.85 + 1.6 * Math.sin(time)
    }
    const fair = Math.hypot(p.x - site.w.x, p.z - site.w.z)
    if (fair < 32 && time >= nextSong && hour >= 9 && hour < 21) {
      cue?.('organ', (32 - fair) / 32)
      nextSong = time + 9.6
    }
  }
}
