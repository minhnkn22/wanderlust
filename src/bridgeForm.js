import { construction, ribAt } from './spans.js'

// Local coordinates [station relative to channel, offset right, height above
// pavement]. A renderer only supplies a quad sink and a ground-depth query.
const chalk = 0xd8cfbf,
  face = 0xbdb4a4,
  ash = 0xa3998c,
  dark = 0x73695e,
  shadow = 0x655d55,
  bone = 0xe6ddcc,
  buff = 0xcac1ae
export function castArch(q, groundDepth, quad, detailed = true) {
  const info = construction(q)
  const {
    first,
    last,
    half,
    towers,
    approaches,
    columns,
    ribWidth,
    tower,
    panel,
    pitch,
  } = info

  // Extrude a closed station/height section between two lateral offsets.
  // Use a separate underside tone for the reflected light under the bridge.
  function beam(a, b, left, right, lo, hi, tone, top = tone, ends = true) {
    const p = [a, left, lo],
      r = [b, left, lo],
      s = [b, right, lo],
      t = [a, right, lo]
    const u = [a, left, hi],
      v = [b, left, hi],
      w = [b, right, hi],
      y = [a, right, hi]
    quad(p, r, v, u, tone)
    quad(t, y, w, s, tone)
    quad(u, v, w, y, top)
    quad(p, t, s, r, shadow)
    if (ends) {
      quad(p, u, y, t, tone)
      quad(r, s, w, v, tone)
    }
  }
  const block = (t, x, b, h, d, w, tone, top) =>
    beam(t - d / 2, t + d / 2, x - w / 2, x + w / 2, b, h, tone, top)
  const cross = (t, h, d, height, tone) =>
    block(t, 0, h - height / 2, h + height / 2, d, 6.76, tone)
  // A bracket with chamfered haunches over each supporting column.
  function head(t, x, r) {
    block(t, x, -1.99, -0.88, 1.38 * r, 1.23, face)
    block(t, x, -1.4, -0.94, 1.66 * r, 1.42, buff)
    for (const k of [-1, 1]) {
      const a = t + k * 0.38 * r,
        b = t + k * 1.57 * r
      for (const w of [x - 0.31, x + 0.31])
        quad(
          [a, w, -1.27],
          [a, w, -2.62],
          [b, w, -1.48],
          [b, w, -1.27],
          face,
        )
      quad(
        [b, x - 0.31, -1.48],
        [b, x + 0.31, -1.48],
        [a, x + 0.31, -2.62],
        [a, x - 0.31, -2.62],
        ash,
      )
    }
  }
  // Deck sits entirely below the continuous playing surface. The parapet
  // follows the exact six-metre strips, including through curved approaches.
  for (let a = first; a < last; a += 6) {
    const b = a + 6
    beam(a, b, -4.82, 4.82, -0.44, -0.042, buff, dark, false)
    for (const k of [-1, 1]) {
      const band = (x, w, bottom, top, tint, cap = tint) =>
        beam(a, b, k * x - w / 2, k * x + w / 2, bottom, top, tint, cap, false)
      band(1.26, 0.38, -1.32, -0.43, dark)
      band(3.35, 0.52, -1.53, -0.38, ash)
      band(3.35, 0.67, -1.58, -1.39, face)
      band(4.63, 0.47, -0.64, -0.35, ash)
      band(4.57, 0.64, -0.18, 0.19, buff, chalk)
      band(4.63, 0.45, 0.18, 0.27, face, chalk)
      band(4.63, 0.43, 0.91, 1.03, face)
      band(4.63, 0.51, 1.02, 1.115, chalk, bone)
      if (detailed) railPanel(quad, a, b, k * 4.63, pitch)
      else {
        // Far view keeps the same amount of open railing and a fully
        // modelled silhouette at a fraction of the close mesh cost.
        const count = Math.round(3 / pitch),
          interval = 6 / count
        for (let j = 0; j < count; j++) {
          const t = a + (j + 0.5) * interval
          block(t, k * 4.63, 0.25, 0.92, interval * 0.43, 0.27, buff)
        }
      }
    }
  }
  // Pair of open ribs. Tie beams and spandrels lie at the same stations,
  // with the arch exposed between bents rather than a solid wall.
  for (const side of [-1, 1]) {
    const x = side * 3.35
    function ring(t) {
      const [upper, lower] = ribAt(q, t)
      const a = x - ribWidth / 2,
        b = x + ribWidth / 2
      return [
        [t, a + 0.085, upper],
        [t, b - 0.085, upper],
        [t, b, upper - 0.12],
        [t, b, lower + 0.1],
        [t, b - 0.08, lower],
        [t, a + 0.08, lower],
        [t, a, lower + 0.1],
        [t, a, upper - 0.12],
      ]
    }
    const tones = [buff, chalk, face, ash, dark, ash, face, chalk]
    let start = ring(-half)
    const segments = detailed ? 88 : 40
    for (let j = 1; j <= segments; j++) {
      const end = ring(-half + (q.span * j) / segments)
      for (let k = 0; k < 8; k++) {
        const l = (k + 1) % 8
        quad(start[k], start[l], end[l], end[k], tones[k])
      }
      start = end
    }
    for (const t of columns) {
      const [upper, lower] = ribAt(q, t)
      block(t, x, upper - 0.46, -1.22, 0.86, 0.88, buff)
      if (upper < -3.25) head(t, x, 0.84)
      block(t, x, upper - 0.26, upper + 0.25, 1.08, 1.04, face)
      if (side === 1) cross(t, (upper + lower) / 2, 0.95, 0.86, ash)
    }
    for (const t of approaches) {
      const floor = -Math.max(3, groundDepth(t, x) + 2.3)
      block(t, x, floor, -1.18, 1.02, 1.04, buff)
      block(t, x, floor - 1, floor + 1.88, 2.16, 2.08, ash)
      head(t, x, 1)
      if (side === 1) {
        cross(t, -1.77, 1.18, 0.82, ash)
        for (let h = -6.45; h > floor + 2; h -= 16)
          cross(t, h, 0.75, 0.82, face)
      }
    }
    for (const t of towers) {
      const lower = ribAt(q, t)[1]
      const floor = Math.min(lower - 2, -groundDepth(t, x) - 3)
      const high = 1.22
      // Tapered portal pier with a setback on each face. The underdeck
      // aperture survives on both sides of the solid transverse diaphragm.
      block(t, x, floor, -0.15, tower, 2.02, face)
      block(t, side * 4.37, floor, -0.24, tower - 0.33, 0.37, buff)
      block(t, side * 4.57, floor + 0.72, -0.97, panel, 0.14, ash)
      for (const k of [-1, 1]) {
        const offset = t + k * (tower * 0.5 - 0.24)
        block(offset, side * 4.46, floor, -0.18, 0.42, 0.31, chalk)
        block(
          t + k * (tower * 0.5 + 0.03),
          side * 3.31,
          floor,
          -0.75,
          0.11,
          0.73,
          ash,
        )
      }
      if (side === 1) {
        block(t, 0, floor, -7.2, tower - 0.35, 5.48, ash)
        for (const offset of [-1.88, 1.88])
          block(t, offset, floor, -7.21, tower + 0.18, 0.68, face)
        cross(t, -7.28, tower + 0.06, 0.62, buff)
        cross(t, -1.86, tower + 0.09, 0.99, ash)
      }
      block(t, side * 3.38, floor - 2, floor + 3.2, tower + 1.07, 3.87, ash)
      block(
        t,
        side * 3.38,
        floor + 2.65,
        floor + 3.45,
        tower + 1.22,
        4.06,
        face,
      )
      // Small access recess below the vertical reveals.
      const opening = lower * 0.7
      block(
        t,
        side * 4.61,
        opening - 0.22,
        opening + 1.26,
        panel + 0.31,
        0.28,
        buff,
      )
      block(t, side * 4.76, opening, opening + 1.08, panel * 0.86, 0.08, dark)
      block(
        t,
        side * 4.64,
        opening - 0.27,
        opening - 0.03,
        panel + 0.55,
        0.51,
        chalk,
      )
      // Low cap at the concrete parapet. No protruding pier
      // extends across the driving line, including on a pitched deck.
      const extent = tower * 0.82
      block(t, side * 4.77, -0.52, high, extent, 0.88, face)
      block(t, side * 4.77, high - 0.21, high - 0.07, extent + 0.15, 1.02, ash)
      block(
        t,
        side * 4.77,
        high - 0.05,
        high + 0.14,
        extent + 0.26,
        1.09,
        chalk,
        bone,
      )
      block(
        t,
        side * 4.77,
        high + 0.14,
        high + 0.24,
        extent + 0.08,
        0.94,
        buff,
        chalk,
      )
    }
  }
  for (const t of [first, last]) {
    // End walls close the slab at the transition to the cut.
    block(t, 0, -5.8, -0.08, 0.72, 9.64, ash)
    for (const k of [-1, 1])
      block(t, k * 4.6, -0.42, 1.14, 0.76, 0.65, face, chalk)
  }
}

// An arched concrete window is open through the whole parapet. Local
// station interpolation eliminates cracks on the inside of tight curves.
function railPanel(quad, a, b, x, pitch) {
  const count = Math.round((b - a) / pitch)
  const step = (b - a) / count,
    radius = step * 0.311,
    thickness = 0.137
  const u = x - thickness,
    v = x + thickness
  const lintel = 0.927,
    sill = 0.255,
    spring = 0.747
  function plate(s, t, y, h, color) {
    quad([s, u, y], [s, u, lintel], [t, u, lintel], [t, u, h], color)
    quad([s, v, y], [t, v, h], [t, v, lintel], [s, v, lintel], color)
    quad([s, u, y], [t, u, h], [t, v, h], [s, v, y], ash)
  }
  for (let i = 0; i < count; i++) {
    const p = a + (i + 0.5) * step
    const l = p - radius,
      r = p + radius
    const left = i === 0 ? a : l - step + radius * 2
    plate(left, l, sill, sill, buff)
    if (i === count - 1) plate(r, b, sill, sill, buff)
    for (const t of [l, r])
      quad([t, u, sill], [t, v, sill], [t, v, spring], [t, u, spring], face)
    let last = l,
      top = spring
    for (let j = 1; j <= 5; j++) {
      const angle = (j * Math.PI) / 5
      const next = p - radius * Math.cos(angle),
        y = spring + radius * Math.sin(angle) * 0.84
      plate(last, next, top, y, buff)
      last = next
      top = y
    }
  }
}
