// Narrow Edwardian frontage set into the wider, walkable waterfront lot.
// The central entrance stays on the shared collision and reception axis.
import { sign } from './world'
const ivory = 0xecdcc8,
  stone = 0xc6ae96,
  ink = 0x282731,
  cream = 0xffedcf,
  brass = 0xc69351
const center = 1.44
function flanks(m, glass, z, y, h, ground) {
  for (const [d, w, c] of [
    [-5.14, 5.68, 0x8a5444],
    [6.64, 2.72, 0x413637],
  ]) {
    m.box(13.7, y + h / 2, z + d, 0.63, h, w, c)
    m.box(13.26, y + h - 0.08, z + d, 0.44, 0.16, w, ink)
    const n = w > 4 ? 3 : 2
    for (let j = 0; j < n; j++) {
      const u = z + d + ((j + 0.5) / n - 0.5) * w
      m.box(13.34, y + 1.62, u, 0.18, 2.3, w / n - 0.26, ink)
      glass.box(
        13.23,
        y + 1.62,
        u,
        0.08,
        2.07,
        w / n - 0.43,
        ground ? 0xffdb9e : 0xc3c9db,
      )
      m.box(13.15, y + 2.11, u, 0.09, 0.064, w / n - 0.3, ink)
      m.box(13.16, y + 0.49, u, 0.32, 0.14, w / n - 0.18, stone)
    }
  }
}
export function innEntrance(group, m, glass, v) {
  const box = (x, h, d, w, b, l, c) => m.box(x, h, v.z + d, w, b, l, c)
  if (!v.terrace) flanks(m, glass, v.z, 0, 4.11, true)
  box(13.83, 3.7, center, 0.42, 0.84, 7.58, ivory)
  box(13.4, 4.04, center, 1.4, 0.18, 7.65, ink)
  for (const d of [-1.73, 1.43, 4.76])
    box(13.8, 1.72, d, 0.45, 3.48, d < 0 ? 1.07 : 0.72, ivory)
  // Recessed walnut jambs, divided transom and a projecting iron canopy.
  for (const side of [-1, 1]) {
    const d = side * 1.04
    box(13.53, 1.47, d, 0.34, 2.94, 0.18, 0x442922)
    box(13.33, 1.58, d, 0.055, 0.54, 0.042, brass)
    m.pole([13.61, 3.61, v.z + d], [12.33, 2.89, v.z + d], 0.019, 0.019, ink, 6)
    m.pole(
      [12.18, 2.88, v.z + side * 1.28],
      [12.18, 3.32, v.z],
      0.062,
      0.062,
      ink,
      6,
    )
    const panel = (x, u) => [x, 2.9 + 0.42 * u, v.z + side * 1.28 * (1 - u)]
    m.quad(panel(12.2, 0), panel(13.7, 0), panel(13.7, 1), panel(12.2, 1), ink)
  }
  box(12.88, 2.83, 0, 1.68, 0.11, 2.61, ink)
  box(12.94, 2.76, 0, 0.82, 0.03, 1.5, 0xffd699)
  box(13.59, 3, 0, 0.08, 0.57, 2.12, 0xffd297)
  sign(group, v.banner, 13.44, 2.59, v.z, 2.03, 0.31, '#362520', '#ffd997')
  for (let j = 0; j < 3; j++) {
    const d = 2.18 + j * 0.87
    box(13.66, 0.44, d, 0.23, 0.89, 0.88, ivory)
    glass.box(13.64, 2.08, v.z + d, 0.06, 2.48, 0.86, 0xffd6a4)
    for (const u of [-0.43, 0.43])
      box(13.56, 2.1, d + u, 0.12, 2.53, 0.073, ink)
    for (const h of [0.86, 1.96, 2.84, 3.33])
      box(13.55, h, d, 0.11, 0.059, 0.9, ink)
    box(13.55, 2.42, d, 0.09, 0.9, 0.036, ink)
  }
}
export function twinBay(m, glass, v, y, top) {
  const z = v.z + center
  const box = (x, h, d, w, b, l, c) => m.box(x, y + h, z + d, w, b, l, c)
  if (!v.terrace) flanks(m, glass, v.z, y, 3.3, false)
  box(13.97, 1.65, 0, 0.22, 3.32, 7.58, ivory)
  for (const side of [-1, 1]) {
    const d = 1.85 * side
    for (const a of [-0.79, 0, 0.79]) {
      const c = Math.cos(a),
        s = Math.sin(a)
      function part(r, h, u, w, b, l, col, batch = m) {
        batch.box(
          14.03 - c * r + s * u,
          y + h,
          z + d + s * r + c * u,
          w,
          b,
          l,
          col,
          a,
        )
      }
      part(1.44, 1.66, 0, 0.24, 3.32, 1.36, ivory)
      part(1.58, 1.81, 0, 0.045, 2.12, 1, ink)
      part(1.61, 1.81, 0, 0.03, 1.99, 0.9, 0xffe7c5, glass)
      for (const t of [-1, 1])
        part(1.62, 1.81, t * 0.534, 0.14, 2.23, 0.09, cream)
      for (const h of [0.83, 1.87, 2.38, 2.79])
        part(1.64, h, 0, 0.06, 0.038, 0.97, ink)
      part(1.64, 1.81, 0, 0.04, 2, 0.023, ink)
      part(1.58, 0.31, 0, 0.08, 0.56, 0.92, stone)
      part(1.63, 0.31, 0, 0.05, 0.47, 0.83, ivory)
      for (const h of [0.69, 2.98, 3.08])
        part(1.59, h, 0, 0.18, 0.065, 1.38, cream)
    }
    if (top) {
      const apex = [14.03, y + 4.65, z + d]
      m.pole(
        [14.03, y + 3.23, z + d],
        [14.03, y + 3.4, z + d],
        1.79,
        1.79,
        ink,
        8,
      )
      m.pole([14.03, y + 3.4, z + d], apex, 1.76, 0.035, 0x253041, 8)
    }
  }
  // Picket rails and alternating inclined steel escape flights.
  box(12.77, 0.1, 0, 1.24, 0.09, top ? 3.08 : 3.34, stone)
  box(12.16, 0.96, 0, 0.055, 0.061, 3.32, cream)
  for (let i = -10; i <= 10; i++)
    box(12.16, 0.56, i * 0.16, 0.029, 0.84, 0.029, cream)
  if (!top) {
    for (const x of [12.45, 12.99]) {
      for (const h of [0.13, 0.96])
        m.pole(
          [x, y + h, z - 0.68],
          [x, y + h + 3.3, z + 0.68],
          0.035,
          0.035,
          stone,
          5,
        )
    }
    for (let i = 0; i < 14; i++)
      box(
        12.72,
        0.13 + (i * 3.3) / 14,
        -0.68 + (i * 1.36) / 14,
        0.58,
        0.041,
        0.13,
        stone,
      )
  } else {
    box(14.16, 3.84, 0, 0.48, 1.42, 7.58, ivory)
    for (const side of [-1, 1]) {
      const a = [13.87, y + 4.47, z + side * 3.04],
        b = [13.87, y + 5.35, z]
      m.tri(a, b, [13.87, y + 4.47, z], ivory)
      m.pole(a, b, 0.065, 0.065, stone, 6)
    }
    for (const t of [-0.26, 0.26]) box(13.7, 3.05, t, 0.043, 3.68, 0.044, stone)
    for (let j = 0; j < 12; j++)
      box(13.7, 1.34 + j * 0.3, 0, 0.04, 0.034, 0.55, stone)
  }
}
