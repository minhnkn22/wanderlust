import { houseFront } from './houseFront.js'
import { ShapeUtils, Vector2 } from 'three'
import { planBlockFace } from './builder/blockFaces.js'
import { streetTrim } from './facades.js'
import { shopfront } from './shopfront.js'

const limestone = 0xe8ddc7,
  bronze = 0x504639,
  iron = 0x313638,
  lamp = 0xdba475

// u runs to the viewer's right, h rises from the threshold, d faces the road.
function frame(shell, edge) {
  const { x, y, z, c, s } = edge
  const yaw = Math.atan2(-s, c)
  const at = (u, h, d = 0) => [x + u * c - d * s, y + h, z + u * s + d * c]
  const box = (u, h, d, w, H, D, tone) =>
    shell.box(...at(u, h, d), w, H, D, tone, yaw)
  const flat = (u, h, d, w, H, tone) => {
    const a = u - w / 2,
      b = u + w / 2,
      l = h - H / 2,
      t = h + H / 2
    shell.quad(at(a, l, d), at(b, l, d), at(b, t, d), at(a, t, d), tone)
  }
  return { at, box, flat, y, w: edge.w }
}

// A low Californian hip or end gable. Construct the ridge from opposing
// midpoints so surveyed skews remain attached at all four eaves.
function ridge(shell, p, roof, finish) {
  const { start, inset, rise, color } = roof
  const [a, b, c, d] = [0, 1, 2, 3].map((i) => p[(start + i) % 4])
  const peak = (t) => [
    ((a[0] + d[0]) * (1 - t) + (b[0] + c[0]) * t) / 2,
    a[1] + rise,
    ((a[2] + d[2]) * (1 - t) + (b[2] + c[2]) * t) / 2,
  ]
  const l = peak(inset),
    r = peak(1 - inset)
  shell.quad(a, b, r, l, color)
  shell.quad(c, d, l, r, color)
  shell.tri(d, a, l, inset ? color : finish.wall)
  shell.tri(b, c, r, inset ? color : finish.wall)
}

// A restrained contact gradient at the foundation and fading runoff
// under a ledge. Work in linear vertex colour. No alpha layer or extra pass.
function wash(shell, start, y, bottom, top) {
  for (let i = start; i < shell.p.length; i += 3) {
    const light = shell.p[i + 1] < y ? bottom : top
    shell.c[i] *= light
    shell.c[i + 1] *= light
    shell.c[i + 2] *= light
  }
}

// A shaped sill. The sloped top catches sun, the drip casts a narrow
// shadow and the masonry below fades back to its dry tone.
function sill(shell, axes, u, y, width, depth, trim, wall) {
  const { at, flat } = axes
  const a = u - width / 2,
    b = u + width / 2
  shell.quad(
    at(a, y, depth),
    at(b, y, depth),
    at(b, y + 0.019, 0.002),
    at(a, y + 0.019, 0.002),
    trim,
  )
  flat(u, y - 0.036, depth, width, 0.072, trim)
  for (const x of [a, b])
    shell.tri(at(x, y, depth), at(x, y - 0.072, depth), at(x, y + 0.019), trim)
  const first = shell.c.length
  flat(u, y - 0.121, 0.014, width, 0.108, wall)
  wash(shell, first, axes.y + y - 0.121, 0.95, 0.32)
}

// Match wallBatch's measured-in-bays opening rhythm and dimensions.
// Cost scales with visible trim, never all the rooms in an apartment row.
function joinery(
  shell,
  axes,
  finish,
  n,
  levels,
  floor,
  top,
  limit = 12,
  main = true,
) {
  if (!levels || n > limit || finish.family === 'steel') return
  const { at, flat, w } = axes
  const { family, wall } = finish
  const tile = family === 'tile',
    wood = family === 'board' || family === 'sash'
  const pitch = w / n,
    H = (top - floor) / levels
  const casing = wood ? limestone : tile ? 0x835e43 : bronze
  if (H < 1.68 || pitch < 1.8) return
  for (let row = 0; row < levels && (row + 1) * n <= limit; row++) {
    const lower = main && floor === 0 && row === 0
    if (!lower && !floor && family === 'sash') break // projecting oriels
    const lobby = lower && (family === 'court' || family === 'sash')
    const datum = floor + row * H
    for (let j = 0; j < n; j++) {
      const door = lower && j === 0
      const u = ((j + 0.5) / n - 0.5) * w
      const side =
        pitch *
        (door
          ? lobby
            ? 0.3
            : 0.18
          : lobby
            ? 0.438
            : tile
              ? 0.213
              : family === 'sash'
                ? 0.29
                : family === 'court'
                  ? 0.36
                  : 0.255)
      const base = datum + H * (door ? 0.008 : lobby ? 0.093 : 0.231)
      const head = datum + H * ((door ? 0.762 : 0.794) - (tile ? 0.143 : 0))
      const mid = (base + head) / 2
      if (!door)
        sill(
          shell,
          axes,
          u,
          base - 0.024,
          side * 2 + 0.196,
          0.154,
          wood ? limestone : finish.cap,
          wall,
        )
      // Hollow limbs let the room panorama and its night lights show.
      for (const k of [-1, 1]) {
        const x = u + k * side
        shell.quad(
          at(x, base),
          at(x, base, 0.077),
          at(x, head, 0.077),
          at(x, head),
          0x544c43,
        )
        flat(x + k * 0.034, mid, 0.077, 0.068, head - base + 0.026, casing)
      }
      if (!tile) {
        flat(u, head + 0.032, 0.078, 2 * side + 0.14, 0.064, casing)
        shell.quad(
          at(u - side, head),
          at(u + side, head),
          at(u + side, head, 0.078),
          at(u - side, head, 0.078),
          iron,
        )
      }
      const bar =
        datum + H * (lobby ? 0.612 : family === 'sash' ? 0.511 : 0.648)
      if (bar < head - 0.018) flat(u, bar, 0.047, 2 * side, 0.046, casing)
      if (door) {
        flat(u, base + 0.087, 0.059, 2 * side, 0.174, bronze)
        flat(u + side * 0.8, Math.min(1.06, mid), 0.092, 0.037, 0.29, 0xc9a775)
      } else if (!tile && family !== 'sash') {
        flat(u, mid, 0.044, 0.041, head - base, casing)
      }
    }
  }
}

function display(shell, axes, unit, level, finish) {
  const { flat, y } = axes
  const { center: u, size: L, id, bg } = unit
  const top = level - 0.86
  const a = u - L * 0.5 + 0.19,
    b = u + L * 0.5 - 0.19
  const entry = a + 1.38
  const left = entry + 0.67
  const span = b - left,
    n = Math.round(span / 1.6)
  const brass = id % 2 ? 0x98a4a6 : 0xb69760
  const paint = parseInt(bg.slice(1), 16)
  // Enamel pilaster shoes, a worn metal edge and a slender brass
  // push plate. Opening clearance stays within the existing jamb.
  for (const x of [a, b]) {
    const first = shell.c.length
    flat(x, 0.226, 0.234, 0.19, 0.45, finish.cap)
    wash(shell, first, y + 0.226, 0.47, 0.91)
    flat(x, 0.466, 0.239, 0.19, 0.034, brass)
  }
  flat(entry, 0.177, 0.158, 1.18, 0.024, brass)
  flat(entry + 0.46, 1.117, 0.102, 0.097, 0.52, brass)
  flat(entry, top - 0.489, 0.098, 1.15, 0.037, brass)
  if (n < 1) return
  // Coloured transom film, fine cap rails and alternating leaded lights.
  const width = span / n
  for (let i = 0; i < n; i++) {
    const x = left + (i + 0.5) * width
    const first = shell.c.length
    flat(
      x,
      top - 0.133,
      0.079,
      width - 0.052,
      0.136,
      i % 2 ? paint : finish.awning,
    )
    wash(shell, first, y + top - 0.133, 1, 0.37)
    if (n <= 8 && !(id % 3)) flat(x, top - 0.306, 0.09, 0.026, 0.193, brass)
    if (i)
      flat(
        left + i * width,
        (top + 0.24) * 0.5,
        0.166,
        0.017,
        top - 0.28,
        brass,
      )
  }
  flat((left + b) / 2, top - 0.203, 0.096, span, 0.029, brass)
  flat((left + b) / 2, 0.131, 0.189, span, 0.022, iron)
  // A pair of contrast bands on the blind hem.
  if (unit.awn) {
    flat(
      u,
      Math.max(2.45, top - 0.225) - 0.138,
      1.024,
      b - a - 0.23,
      0.017,
      parseInt(unit.ink.slice(1), 16),
    )
  }
}

// The same atlas serves transom signs and the two faces of a projecting board.
function blade(labels, at, id, u, d, base, w, h) {
  for (const k of [-1, 1]) {
    const point = (x, y) => at(u + k * 0.077, base + y, d - k * x)
    labels.label(
      id,
      false,
      point(-w / 2, 0),
      point(-w / 2, h),
      point(w / 2, h),
      point(w / 2, 0),
    )
  }
}

function dressShop(shell, labels, plan, axes) {
  const { shops, motif, top, finish, face } = plan
  const { at, box, flat } = axes
  const { level, units } = shops
  const { w } = face
  if (shops.upper)
    joinery(
      shell,
      axes,
      finish,
      Math.max(1, Math.round(w / finish.pitch)),
      shops.upper,
      level,
      top,
      14,
    )
  for (const unit of units) display(shell, axes, unit, level, finish)
  if (motif === 'deco') {
    // A run of vertical piers and a stepped limestone crest. Match the bay
    // count used by the glazing shader, including narrow end bays.
    const n = Math.max(1, Math.round(w / finish.pitch))
    const h = top - level
    for (let i = 0; i <= n; i++) {
      const u = (i / n - 0.5) * (w - 0.32)
      const rise = 0.28 + 0.15 * Math.min(3, Math.min(i, n - i))
      const pierWidth = i === 0 || i === n ? 0.32 : 0.22
      box(
        u,
        level + (h + rise) / 2,
        0.119,
        pierWidth,
        h + rise,
        0.298,
        finish.wall,
      )
      for (const k of [-1, 1])
        flat(
          u + k * 0.055,
          level + 0.5 * (h + rise),
          0.272,
          0.026,
          0.86 * (h + rise),
          finish.cap,
        )
      if (i < n) {
        const a = w / n
        const y = top + 0.25 + 0.15 * Math.min(3, Math.min(i, n - i - 1))
        const m = w * ((i + 0.5) / n - 0.5)
        box(m, (y + top) / 2, -0.13, a, y - top, 0.305, finish.wall)
        box(m, y + 0.04, -0.086, a, 0.086, 0.44, finish.cap)
      }
    }
    const width = Math.min(2.62, w * 0.21)
    box(0, top + 0.46, 0.014, width, 1.07, 0.58, finish.wall)
    for (const [y, depth, color] of [
      [0.82, 0.7, finish.cap],
      [0.925, 0.75, limestone],
      [1.03, 0.79, bronze],
    ])
      box(0, top + y, 0.048, width + depth - 0.5, 0.102, depth, color)
    for (let i = -2; i <= 2; i++) {
      const H = 0.48 - 0.1 * Math.abs(i)
      flat(
        i * width * 0.153,
        top + 0.17 + H / 2,
        0.31,
        width * 0.088,
        H,
        finish.cap,
      )
    }
  } else if (motif === 'brick') {
    // Projecting terracotta corbels with a deep shadow joint behind them.
    const n = Math.min(42, Math.floor(w / 0.53))
    box(0, top + 0.105, 0.016, w, 0.27, 0.28, finish.wall)
    box(0, top + 0.238, 0.057, w, 0.12, 0.46, finish.cap)
    flat(0, top + 0.102, 0.165, w, 0.13, bronze)
    for (let i = 0; i < n; i++)
      box(
        ((i + 0.5 - n / 2) * w) / n,
        top + 0.11,
        0.18,
        0.185,
        0.157,
        0.138,
        finish.cap,
      )
    if (shops.upper) box(0, level + 0.21, 0.042, w, 0.13, 0.26, limestone)
  } else {
    box(0, top + 0.103, -0.074, w, 0.21, 0.24, finish.wall)
    box(0, top + 0.23, -0.036, w + 0.114, 0.078, 0.365, finish.cap)
  }
  // Gooseneck lamps stay above the public walking clearance. A luminous
  // underside uses the shared night shader rather than adding point lights.
  for (const { center, size, id, awn } of units) {
    const reach = level - 0.015
    if (!awn && !(id % 2)) continue
    for (const k of [-1, 1]) {
      const u = center + k * Math.min(size * 0.27, 1.41)
      box(u, reach + 0.1, 0.292, 0.04, 0.039, 0.44, iron)
      box(u, reach + 0.04, 0.504, 0.038, 0.14, 0.038, iron)
      box(u, reach - 0.038, 0.504, 0.23, 0.067, 0.154, iron)
      box(u, reach - 0.076, 0.504, 0.163, 0.022, 0.124, lamp)
    }
  }
  // Large callout legible while moving past the corner, high enough to
  // clear the end of the adjoining awning. The housing has an enamel back.
  const unit = units.find((u) => u.awn)
  if (!unit || w < 8) return
  const accent = parseInt(unit.bg.slice(1), 16)
  const u = unit.center - unit.size * 0.5 + 0.29,
    y = level - 0.43
  box(u, y + 0.414, 0.95, 0.072, 0.062, 1.77, iron)
  box(u, y + 0.258, 1.04, 0.049, 0.28, 0.049, bronze)
  box(u, y, 0.99, 0.142, 0.509, 1.417, accent)
  blade(labels, at, unit.id, u, 0.99, y - 0.206, 1.35, 0.412)
}

// A return sign wraps the corner in a driver's line of sight. Its support and
// lintel follow the actual adjacent edge even when the corner is chamfered.
function cornerSign(shell, glass, labels, axes, edge, first, shops) {
  const { at, box, flat } = axes
  const unit = first ? shops.units.at(-1) : shops.units[0]
  const w = Math.min(4.4, edge.w * 0.69)
  const u = (first ? -1 : 1) * (0.5 * (edge.w - w) - 0.36)
  const h = w * 0.295
  const y = shops.level - h * 0.5 - 0.22
  box(u, y, 0.108, w + 0.14, h + 0.117, 0.25, iron)
  box(u, y + h * 0.5 + 0.097, 0.194, w + 0.29, 0.082, 0.451, limestone)
  const pt = (a, b) => at(u + a * w * 0.5, y + b * h * 0.5, 0.248)
  labels.label(unit.id, false, pt(-1, -1), pt(-1, 1), pt(1, 1), pt(1, -1))
  // Wrap the end tenant's merchandise window and colour around the corner.
  // Side façades may already abut a neighbouring lot. Keep deep features
  // above head height, and all of the glazing inside the wall length.
  const a = u - w * 0.5,
    b = u + w * 0.5,
    base = 0.435
  const head = y - h * 0.5 - 0.022
  const paint = parseInt(unit.bg.slice(1), 16),
    trim = parseInt(unit.ink.slice(1), 16)
  glass.quad(
    at(a, base, 0.088),
    at(a, head, 0.088),
    at(b, head, 0.088),
    at(b, base, 0.088),
    0xb3b7b5,
  )
  flat(u, base * 0.5, 0.114, w, base, paint)
  sill(shell, axes, u, base, w, 0.182, limestone, paint)
  flat(u, 0.11, 0.139, w, 0.036, trim)
  const n = Math.max(2, Math.round(w / 1.48))
  for (let i = 0; i <= n; i++) {
    const x = a + (w * i) / n
    box(x, (base + head) * 0.5, 0.111, 0.079, head - base, 0.131, iron)
    flat(x, (base + head) * 0.5, 0.188, 0.017, head - base, trim)
  }
  flat(u, head - 0.31, 0.171, w, 0.062, iron)
  if (!unit.awn) return
  const drop = Math.min(2.62, head - 0.42)
  if (drop < 2.46) return
  const wall = drop + 0.37
  shell.quad(
    at(a, wall, 0.25),
    at(b, wall, 0.25),
    at(b, drop, 0.89),
    at(a, drop, 0.89),
    paint,
  )
  flat(u, drop - 0.085, 0.89, w, 0.17, paint)
  flat(u, drop - 0.124, 0.901, w, 0.021, trim)
  for (const x of [a, b])
    shell.tri(at(x, wall, 0.25), at(x, drop, 0.89), at(x, drop, 0.25), paint)
}

// A two-storey corner shop. Both street walls share the same overhanging
// cornice, fabric section and ground-floor joinery around the corner.
function cornerShop(shell, glass, labels, plan, edge, axes, hand) {
  const { at, box, flat } = axes
  const { w } = edge
  const { finish, top, shops } = plan
  const unit = shops.units.find((q) => q.category) ?? shops.units[0]
  const teal = 0x2d5a54
  const steps = Math.max(1, Math.round(w / 3.6))
  const pitch = w / steps
  const spans = Math.min(4, steps)
  const H = 3.94
  shell.wall(
    at(-w / 2, H),
    at(-w / 2, top),
    at(w / 2, top),
    at(w / 2, H),
    finish,
    steps,
    1,
    edge.i,
    1,
  )
  shell.wall(
    at(-w / 2, 0),
    at(-w / 2, H),
    at(w / 2, H),
    at(w / 2, 0),
    finish,
    steps,
    1,
    edge.i,
  )
  joinery(shell, axes, finish, steps, 1, H, top)
  for (const [y, h, d, tone] of [
    [H - 0.05, 0.22, 0.31, limestone],
    [H + 0.099, 0.082, 0.43, finish.wall],
    [top - 0.13, 0.3, 0.55, finish.cap],
    [top + 0.072, 0.128, 0.91, finish.wall],
    [top + 0.218, 0.162, 0.58, limestone],
  ]) {
    box(0, y, d * 0.36, w, h, d, tone)
  }
  const a = hand * (w / 2 - 0.38),
    b = a - hand * (spans * pitch - 0.76)
  const left = Math.min(a, b),
    right = Math.max(a, b)
  const count = Math.round((right - left) / 0.39)
  for (let i = 0; i < count; i++)
    box(
      left + ((i + 0.5) * (right - left)) / count,
      top - 0.321,
      0.358,
      0.139,
      0.207,
      0.516,
      limestone,
    )
  for (let i = 0; i <= spans; i++) {
    const u = hand * (w * 0.5 - i * pitch)
    const center = i === 0 ? u - 0.29 * hand : u
    box(
      center,
      top * 0.5,
      0.042,
      i === 0 ? 0.58 : 0.241,
      top,
      0.193,
      finish.wall,
    )
    box(center, top - 0.56, 0.132, 0.328, 0.138, 0.197, finish.cap)
    box(center, top - 0.438, 0.13, 0.38, 0.103, 0.264, finish.wall)
    if (i === spans) break
    const bay = u - hand * pitch * 0.5
    box(bay, top - 0.631, 0.04, pitch - 0.44, 0.349, 0.107, finish.cap)
    flat(bay, top - 0.631, 0.107, pitch - 0.62, 0.209, teal)
    const L = bay - pitch * 0.5 + 0.36,
      R = bay + pitch * 0.5 - 0.36
    const base = i === 0 ? 0.056 : 0.481
    box(bay, 1.61, 0.034, R - L + 0.172, 3.23, 0.081, bronze)
    glass.quad(
      at(L, base, 0.091),
      at(L, 3.11, 0.091),
      at(R, 3.11, 0.091),
      at(R, base, 0.091),
      0xb8bab0,
    )
    box(bay, base * 0.5, 0.064, R - L + 0.172, base, 0.117, finish.cap)
    box(bay, (3.12 + base) * 0.5, 0.108, 0.062, 3.12 - base, 0.076, bronze)
    box(bay, 2.31, 0.105, R - L, 0.071, 0.071, bronze)
    const brass = 0xc4a574
    for (const k of [-1, 1]) {
      flat(
        bay + k * 0.249 * pitch,
        2.31,
        0.15,
        pitch * 0.495 - 0.37,
        0.017,
        brass,
      )
      if (i === 0) {
        flat(bay + k * 0.084, 1.028, 0.125, 0.054, 0.47, brass)
        flat(
          bay + k * 0.24 * pitch,
          0.203,
          0.139,
          pitch * 0.48 - 0.39,
          0.16,
          bronze,
        )
      }
    }
    if (i) {
      sill(shell, axes, bay, base, R - L + 0.18, 0.19, limestone, finish.cap)
      const first = shell.c.length
      flat(bay, 0.193, 0.136, R - L + 0.164, 0.385, teal)
      wash(shell, first, edge.y + 0.193, 0.41, 0.9)
      for (let j = 0; j < 2; j++)
        flat(
          bay + ((j - 0.5) * (R - L)) / 2,
          0.26,
          0.152,
          (R - L) / 2 - 0.085,
          0.189,
          0x244b46,
        )
    }
  }
  // Barrel cloth and rounded ends. The seam between the two walls turns
  // through a quarter circle, matching the end of the return canopy.
  const hem = 2.45
  const section = (k) => [
    0.1 + 1.23 * Math.cos((k * Math.PI) / 14),
    hem + 0.21 + 1.06 * Math.sin((k * Math.PI) / 14),
  ]
  const corner = (hand * w) / 2
  const end = corner - hand * (spans * pitch - 0.32)
  const arch = (u, k, turn = 0) => {
    const [d, y] = section(k)
    return at(u + hand * d * Math.sin(turn), y, d * Math.cos(turn))
  }
  for (let k = 0; k < 7; k++) {
    const tone = k > 4 ? 0x246455 : 0x194d44
    shell.quad(
      arch(end, k),
      arch(corner, k),
      arch(corner, k + 1),
      arch(end, k + 1),
      tone,
    )
    shell.tri(arch(end, k), arch(end, k + 1), at(end, hem + 0.21, 0.12), tone)
    if (hand > 0)
      for (let t = 0; t < 8; t++) {
        const x = (t * Math.PI) / 16,
          b = ((t + 1) * Math.PI) / 16
        shell.quad(
          arch(corner, k, x),
          arch(corner, k, b),
          arch(corner, k + 1, b),
          arch(corner, k + 1, x),
          tone,
        )
        if (!k) {
          const A = arch(corner, k, x),
            B = arch(corner, k, b)
          shell.quad(
            A,
            B,
            [B[0], B[1] - 0.21, B[2]],
            [A[0], A[1] - 0.21, A[2]],
            teal,
          )
        }
      }
  }
  flat(
    (end + corner) / 2,
    hem + 0.105,
    1.33,
    Math.abs(end - corner),
    0.21,
    teal,
  )
  flat(
    (end + corner) / 2,
    hem + 0.045,
    1.342,
    Math.abs(end - corner),
    0.029,
    0xd1c5a2,
  )
  const sign = corner - hand * 2
  labels.label(
    unit.id,
    false,
    at(sign - 0.51, hem - 0.024, 1.368),
    at(sign - 0.51, hem + 0.267, 1.368),
    at(sign + 0.51, hem + 0.267, 1.368),
    at(sign + 0.51, hem - 0.024, 1.368),
  )
}

export function blockFaces({
  lot,
  y,
  street,
  style,
  shell,
  glass,
  labels,
  portal,
  detail = false,
  plan = planBlockFace({ lot, y, street, style }),
}) {
  const { ring, walls, face, top, levels, finish } = plan
  const shops = detail && labels && glass && shell.wall && plan.shops
  // Preserve the survey polygon, including L-shaped roofs, around a common
  // level datum. Don't fan-triangulate across an open courtyard.
  const roof = ring.map(([x, z]) => [lot.x + x, y + top, lot.z + z])
  for (const [a, b, c] of ShapeUtils.triangulateShape(
    ring.map(([x, z]) => new Vector2(x, z)),
    [],
  ))
    shell.tri(roof[a], roof[c], roof[b], 0x897e70)
  if (plan.roof) ridge(shell, roof, plan.roof, finish)

  for (const edge of walls) {
    const { w, i } = edge
    const axes = frame(shell, edge)
    const { at, box } = axes
    const l = -w / 2,
      r = w / 2
    shell.quad(at(l, -3), at(l, 0), at(r, 0), at(r, -3), 0x81786c)
    if (
      shops &&
      plan.motif === 'cornice' &&
      (edge === face ||
        i === (face.i + plan.accent.return + walls.length) % walls.length)
    ) {
      cornerShop(
        shell,
        glass,
        labels,
        plan,
        edge,
        axes,
        edge === face ? plan.accent.return : -plan.accent.return,
      )
      continue
    }
    if (shops && edge === face) {
      const active = portal
        ? {
            ...shops,
            level: Math.max(portal.room.height, shops.level),
            opening: portal.room,
            units: shops.units.filter(
              (u) =>
                Math.abs(u.center) - u.size * 0.5 >= portal.room.width * 0.5,
            ),
          }
        : shops
      shopfront(shell, glass, labels, edge, active, top, finish)
      dressShop(shell, labels, portal ? { ...plan, shops: active } : plan, axes)
      continue
    }
    if (
      detail &&
      edge === face &&
      shell.wall &&
      houseFront({ lot, street, style, plan, axes, shell, glass })
    )
      continue
    const vertices = [at(l, 0), at(l, top), at(r, top), at(r, 0)]
    const start = shell.c.length
    const n = Math.max(1, Math.round(w / finish.pitch))
    if (!shell.wall || w < 1.45 || top < 2.3)
      shell.quad(...vertices, finish.wall)
    else shell.wall(...vertices, finish, n, levels, i, edge === face ? 0 : 1)
    wash(shell, start, y + 0.01, 0.65 + ((finish.seed + i) % 5) * 0.034, 0.957)
    if (!detail || w < 3.9 || top < 3) continue
    if (edge === face) {
      if (shell.wall) joinery(shell, axes, finish, n, levels, 0, top)
      // The base ends either side of the first-bay entrance.
      const opening =
        (w / n) *
        (finish.family === 'court' || finish.family === 'sash' ? 0.3 : 0.18)
      const jamb = l + (w / n) * 0.5
      for (const [a, b] of [
        [l, jamb - opening - 0.057],
        [jamb + opening + 0.057, r],
      ]) {
        if (b - a < 0.15) continue
        const first = shell.c.length
        axes.flat((a + b) * 0.5, 0.1, 0.029, b - a, 0.2, finish.cap)
        wash(shell, first, y + 0.1, 0.39, 0.83)
        axes.flat((a + b) * 0.5, 0.209, 0.033, b - a, 0.025, limestone)
      }
      streetTrim(
        shell,
        (u, h, d) => at((u - 0.5) * w, h, d),
        w,
        top,
        levels,
        finish,
      )
      continue
    }
    if (!face) continue
    const next = i === (face.i + 1) % walls.length
    const prev = face.i === (i + 1) % walls.length
    if (!next && !prev) continue
    box(0, top - 0.094, 0.012, w, 0.194, 0.296, finish.cap)
    // End walls catch the first view on a cross street. A second shadow
    // line under the cornice, plaster base and a few real opening reveals
    // keep the same construction around the corner.
    const seam = shell.c.length
    axes.flat(0, top - 0.31, 0.022, w, 0.25, finish.wall)
    wash(shell, seam, y + top - 0.31, 0.94, 0.44)
    axes.flat(0, 0.133, 0.02, w, 0.26, finish.cap)
    if (!shops && shell.wall)
      joinery(shell, axes, finish, n, levels, 0, top, 4, false)

    if (shops && w >= 5.8 && Math.abs(edge.c * face.c + edge.s * face.s) < 0.48)
      cornerSign(shell, glass, labels, axes, edge, next, shops)
  }
  return plan
}
