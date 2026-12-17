import { elevation, streetTrim, gable } from './facades.js'
import { endBays } from './endBays.js'
import { shopfront } from './shopfront.js'
import { gallery } from './homeFront.js'
// Urban massing in a road-facing frame. Door hardware and lower details
// hug the shell. Cantilevers begin above pedestrians.
export function roadFront(shell, plan, pt, box, labels) {
  const { w, d, finish, levels, top, shops, alcove } = plan
  const { seed, wall, cap, awning, family } = finish
  const ledge = 0xebe3d4,
    steel = 0x363c40
  const t = d * 0.5
  const face = (u, y, v) => pt(u, y, t + v)
  const band = (x, y, reach, span, height, depth, col) =>
    box(x, y, t + reach, span, height, depth, col)
  const front = (left, right, y, h, v, col) =>
    shell.quad(
      face(left, y, v),
      face(right, y, v),
      face(right, y + h, v),
      face(left, y + h, v),
      col,
    )
  const floor = top / levels
  // Long walls seen obliquely from a moving car need a silhouette at both
  // ends. Side pilasters divide an unbroken row of windows into wings.
  const leaves = Math.max(1, Math.min(4, Math.round(d / 7)))
  for (const side of [-1, 1]) {
    const x = side * w * 0.5
    const roof = family === 'tile' || family === 'board'
    box(
      x,
      top - 0.16,
      0,
      roof ? 0.78 : 0.58,
      0.19,
      d + 0.52,
      roof ? cap : ledge,
    )
    for (let i = 0; i <= leaves; i++) {
      const at = (i / leaves - 0.5) * (d - 0.42)
      box(
        x + side * 0.046,
        top * 0.5,
        at,
        0.17,
        top,
        0.271,
        roof ? ledge : wall,
      )
    }
    if (shops) {
      // Project the first and last tenant onto the respective returns.
      // Positive local X is viewer right on the principal elevation.
      const span = Math.min(4.8, d * 0.63)
      const base = shops.level - 1.48,
        Z = t - 0.56 - span * 0.5
      const unit = side > 0 ? shops.units.at(-1) : shops.units[0]
      const at = (u, h) => pt(x + side * 0.173, h, Z - side * u * span * 0.5)
      box(x + side * 0.088, base + 0.725, Z, 0.15, 1.503, span + 0.11, steel)
      labels.label(
        unit.id,
        false,
        at(-1, base),
        at(-1, base + 1.43),
        at(1, base + 1.43),
        at(1, base),
      )
      box(x + side * 0.21, base + 1.52, Z, 0.456, 0.128, span + 0.36, ledge)
    } else if (levels > 1 && d > 8 && seed % 3 === 0 && family !== 'sash') {
      const point = (u, Y, v) => pt(x + side * v, Y, -side * u)
      const span = Math.min(3, d * 0.36)
      gallery(shell, point, -span, span, floor + 0.182, ledge, cap)
    }
  }
  // A stepped parapet masks the flat roof and changes silhouette at speed.
  if (shops || family === 'court' || family === 'sash') {
    const x = seed % 2 ? w * 0.23 : -w * 0.23,
      span = Math.min(8, w * 0.43)
    if (seed % 3) {
      band(x, top + 0.34, -0.15, span, 0.61, 0.37, wall)
      band(x, top + 0.68, -0.14, span + 0.27, 0.1, 0.54, cap)
      if (seed % 5 === 2)
        band(x, top + 0.87, -0.15, span * 0.61, 0.34, 0.39, wall)
      for (let i = 0; i < 3; i++)
        front(
          x - 0.94 + i * 0.72,
          x - 0.56 + i * 0.72,
          top + 0.24,
          0.19,
          0.054,
          cap,
        )
    }
  }
  // Clay barrel ends and a dark timber underside on mission-style eaves.
  if (family === 'tile' && !shops) {
    const n = Math.min(84, Math.ceil(w / 0.26))
    for (let i = 0; i < n; i++) {
      const u = w * (i / n - 0.5),
        v = u + w / n
      shell.tri(
        face(u, top - 0.56, 0.553),
        face((u + v) * 0.5, top - 0.43, 0.545),
        face(v, top - 0.56, 0.553),
        i % 3 ? 0xad6344 : 0xcd8455,
      )
      if (i % 4 === 1) band(u, top - 0.78, 0.22, 0.123, 0.17, 0.49, 0x544039)
    }
    // A loggia with curved spandrels, projecting over the first storey.
    if (levels >= 2 && w >= 8) {
      const n = Math.min(5, Math.max(2, Math.round(w / 3.55)))
      for (let k = 0; k < n; k++) {
        const radius = (w * 0.47) / n
        const mid = (2 * k + 1 - n) * radius
        const at = (i, max = false) =>
          face(
            mid - 0.91 * radius * Math.cos((i * Math.PI) / 9),
            floor + (max ? 2.72 : 1.48 + 1.132 * Math.sin((i * Math.PI) / 9)),
            0.936,
          )
        for (let i = 0; i < 9; i++)
          shell.quad(at(i), at(i + 1), at(i + 1, true), at(i, true), wall)
        for (const side of [-1, 1])
          band(
            mid + side * 0.955 * radius,
            floor + 1.45,
            0.909,
            0.092 * radius,
            2.55,
            0.109,
            wall,
          )
      }
      band(0, floor + 0.15, 0.48, w * 0.95, 0.259, 1, ledge)
      band(0, floor + 2.72, 0.48, w * 0.95, 0.121, 1, cap)
      band(0, floor + 0.01, 0.88, w * 0.94, 0.09, 0.14, 0x6d5949)
      band(0, floor + 0.48, 0.864, w * 0.94, 0.526, 0.122, wall)
      band(0, floor + 0.76, 0.864, w * 0.94, 0.085, 0.17, cap)
    }
  }
  if (shops) {
    // Short theatre-style band frames the top of a low strip building.
    if (alcove === 'marquee' && levels === 1) {
      band(0, top - 0.02, 0.52, w + 0.35, 0.34, 1.16, ledge)
      for (const v of [-0.11, 0.09])
        front(
          -w * 0.5,
          w * 0.5,
          top + v,
          0.066,
          1.114,
          shops.units[0].id % 3 ? 0xa95538 : 0x295359,
        )
    }
    return
  }
  if (family === 'sash' && levels >= 2) {
    if (levels >= 3 && w > 8 && seed % 3 === 1) {
      // Zigzag steel egress stair hung against a secondary elevation.
      const x = w * 0.5
      for (let j = 1; j < Math.min(5, levels); j++) {
        const y = j * floor,
          step = j % 2 ? 1 : -1
        box(x + 0.595, y, 0, 1.21, 0.138, 4.36, steel)
        for (const k of [0.1, 1.04])
          box(x + 1.17, y + k, 0, 0.07, 0.058, 4.25, steel)
        for (let i = -6; i <= 6; i++)
          box(x + 1.17, y + 0.55, i * 0.35, 0.049, 1.02, 0.052, steel)
        if (j === 1) continue
        for (let i = 0; i < 13; i++) {
          box(
            x + 0.61,
            y - (i * floor) / 13,
            step * (1.59 - i * 0.265),
            0.88,
            0.065,
            0.274,
            steel,
          )
        }
        for (const delta of [0.04, 0.97]) {
          const a = y + delta,
            b = y + delta - floor,
            u = step * 1.63
          shell.quad(
            pt(x + 1.061, a, u),
            pt(x + 1.061, b, -u),
            pt(x + 1.061, b + 0.081, -u),
            pt(x + 1.061, a + 0.081, u),
            steel,
          )
        }
      }
    }
    const count = Math.max(1, Math.min(4, Math.floor(w / 6)))
    const pitch = w / count
    const tone = seed % 2 ? 0x5a5c56 : 0xb3aa96
    for (let i = 0; i < count; i++) {
      const x = (i + 0.5 - count * 0.5) * pitch + pitch * 0.16
      const span = Math.min(pitch * 0.55, 4.42)
      band(x, 1.29, 0.043, span + 0.27, 2.58, 0.13, steel)
      band(x, 1.23, 0.115, span, 2.46, 0.042, tone)
      for (let k = 0; k < 5; k++)
        front(
          x - 0.5 * span,
          x + 0.5 * span,
          0.18 + k * 0.455,
          0.028,
          0.142,
          steel,
        )
      const l = x - span * 0.5
      for (let k = 0; k < 4; k++)
        front(
          l + span * (k + 0.08) * 0.25,
          l + span * (k + 0.92) * 0.25,
          2.068,
          0.225,
          0.145,
          0x394859,
        )
      // Address canopy over a front door beside each garage.
      const u = x - pitch * 0.438
      band(u, 1.21, 0.067, 1.53, 2.42, 0.16, ledge)
      front(u - 0.58, u + 0.58, 0.05, 2.236, 0.16, seed % 2 ? awning : steel)
      front(u - 0.411, u + 0.411, 1.284, 0.775, 0.17, 0x49585b)
      band(u, 2.55, 0.351, 1.88, 0.136, 0.74, cap)
    }
    return
  }
  if ((family === 'board' || family === 'court') && levels >= 2) {
    const span = Math.min(w * 0.29, 4),
      x = (seed % 2 ? 0.16 : -0.16) * w
    gallery(shell, face, x - span, x + span, floor + 0.25, ledge, cap)
    if (alcove === 'deck')
      for (const u of [x - span, x + span]) {
        band(u, floor + 1.682, 1.07, 0.116, 2.96, 0.122, ledge)
        band(u, floor + 3.1, 0.62, 0.19, 0.132, 1.39, cap)
      }
  }
  if (family === 'board') {
    // Local raised lintels, not a flat stripe around all four sides.
    const count = Math.max(1, Math.round(w / finish.pitch))
    for (let k = 0; k < count; k++) {
      const u = w * ((k + 0.5) / count - 0.5)
      band(u, 2.76, 0.064, (w * 0.73) / count, 0.106, 0.19, ledge)
      if (k) band(u, 0.647, 0.072, (w * 0.64) / count, 0.094, 0.22, cap)
    }
    if (seed % 3 === 2) {
      const u = w * 0.28
      box(u, top + 0.679, -d * 0.12, 0.78, 2.22, 0.74, 0x9c664e)
      box(u, top + 1.82, -d * 0.12, 0.963, 0.12, 0.923, 0x6f5649)
    }
  }
}

// Repeat bays across the surveyed mass. Large low sheds, urban blocks
// and distant houses share their exact oriented collision rectangle.
export function frontage(
  s,
  parcel,
  chapter,
  city,
  hall,
  detail,
  glass,
  labels,
) {
  const { x, y, z, w, d, angle, h, shops } = parcel
  const c = Math.cos(angle),
    a = Math.sin(angle)
  const pt = (u, y0, t) => [x + c * u + a * t, y + y0, z + c * t - a * u]
  const box = (u, v, t, width, height, depth, color) =>
    s.box(...pt(u, v, t), width, height, depth, color, angle)
  const warehouse = parcel.warehouse ?? (!city && hall),
    finish = parcel.finish ?? elevation(x, z, { chapter, warehouse })
  const levels =
    parcel.levels ??
    (warehouse ? 1 : Math.min(10, Math.max(city ? 2 : 1, Math.round(h / 3.22))))
  const top = parcel.top ?? (warehouse ? Math.max(5, h) : levels * 3.29)
  // The foundation only extends downwards. The wall is the elevation itself
  // so there are no overlapping coplanar signs or windows in the far view.
  const depth = parcel.foundation ?? 8
  box(0, -depth * 0.5, 0, w, depth, d, 0x776f64)
  if (parcel.apron && shops) {
    const count = Math.ceil(w / 1.75)
    for (let j = 0; j < count; j++) {
      const l = w * (j / count - 0.5),
        r = l + w / count - 0.017
      const t = 0.5 * d
      s.quad(
        pt(l, -0.016, t),
        pt(r, -0.016, t),
        pt(r, -0.036, t + 1.92),
        pt(l, -0.036, t + 1.92),
        j % 3 === 0 ? 0xb3a891 : 0xc4b7a4,
      )
      s.quad(
        pt(l, -0.036, t + 1.92),
        pt(r, -0.036, t + 1.92),
        pt(r, -0.32, t + 1.92),
        pt(l, -0.32, t + 1.92),
        0x8f8778,
      )
    }
  }
  box(0, top + 0.08, 0, w + 0.29, 0.17, d + 0.29, finish.cap)
  const ridge =
    (warehouse || finish.family === 'tile' || finish.family === 'board') &&
    levels <= 3 &&
    d > 5 &&
    w > 6
  const corners = [
    [-1, -1],
    [1, -1],
    [1, 1],
    [-1, 1],
  ].map(([u, v]) => pt(u * w * 0.5, top + 0.164, v * d * 0.5))
  if (!ridge || !gable(s, corners, finish))
    box(-w * 0.22, top + 0.44, -d * 0.16, w * 0.25, 0.69, d * 0.14, 0x8b8983)
  endBays(box, w, d, top, warehouse, detail && (!parcel.face || warehouse))
  if (shops) shopfront(s, glass, labels, parcel.face, shops, top, finish)
  if (detail && !warehouse && parcel.face) roadFront(s, parcel, pt, box, labels)
  for (const k of [-1, 1]) {
    const front = (u, v, t) => pt((u - 0.5) * w, v, k * (d * 0.5 + t))
    const side = (u, v, t) => pt(k * (w * 0.5 + t), v, (u - 0.5) * d)
    for (const [wall, L, idx] of [
      [front, w, 0],
      [side, d, 1],
    ]) {
      if (shops && idx === 0 && k === 1) continue
      s.wall(
        wall(0, 0, 0),
        wall(0, top, 0),
        wall(1, top, 0),
        wall(1, 0, 0),
        finish,
        Math.max(1, Math.round(L / finish.pitch)),
        levels,
        idx + (k + 1),
        parcel.face && (idx || k < 0) && !warehouse ? 1 : 0,
      )
    }
    if (detail && !warehouse && (!parcel.face || (k === 1 && !shops)))
      streetTrim(s, front, w, top, levels, finish)
    if (!warehouse) continue
    if (detail) {
      const n = Math.min(6, Math.max(1, Math.floor(w / 6)))
      for (let j = 0; j < n; j++) {
        const u = ((j + 0.5) / n - 0.5) * w,
          span = Math.min(4.4, (w / n) * 0.72)
        box(u, 1.74, k * d * 0.5, span, 3.48, 0.19, 0x443f39)
        box(u, 1.65, k * (d * 0.5 + 0.09), span - 0.31, 3.28, 0.1, 0x95978f)
        box(u, 3.52, k * (d * 0.5 + 0.32), span + 0.31, 0.13, 0.81, finish.cap)
        for (let step = 1; step < 7; step++)
          s.quad(
            ...[
              [0, 0],
              [0, 1],
              [1, 1],
              [1, 0],
            ].map(([l, v]) =>
              pt(
                u + (l - 0.5) * (span - 0.31),
                step * 0.46 + 0.032 * v,
                k * (d * 0.5 + 0.155),
              ),
            ),
            0x676963,
          )
      }
    }
  }
}
