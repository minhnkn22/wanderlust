import { planHouseFront } from './builder/houseFront.js'
import { project } from './drivePath.js'

const iron = 0x373530,
  bronze = 0xb08754,
  shade = 0x57473b

// Room light, glass and curtains come from WallBatch. Give the masonry a
// return at each opening and project the sill so it reads on an oblique pass.
function casement(shell, axes, house, x, base, H, family, outer) {
  const { flat, at } = axes,
    { trim, paint, pitch, tile, shutters } = house
  const side =
    pitch * { tile: 0.213, sash: 0.29, court: 0.36, board: 0.255 }[family]
  const bottom = base + H * 0.231,
    head = base + H * (tile ? 0.651 : 0.794),
    mid = (bottom + head) * 0.5
  const sill = side + 0.1
  shell.quad(
    at(x - sill, bottom, 0.154),
    at(x + sill, bottom, 0.154),
    at(x + sill, bottom + 0.012),
    at(x - sill, bottom + 0.012),
    trim,
  )
  flat(x, bottom - 0.046, 0.154, sill * 2, 0.092, trim)
  flat(x, bottom - 0.112, 0.012, sill * 2 - 0.05, 0.046, shade)
  for (const k of [-1, 1]) {
    const u = x + k * side
    shell.quad(
      at(u, bottom),
      at(u, head),
      at(u, head, 0.076),
      at(u, bottom, 0.076),
      shade,
    )
    flat(u + k * 0.039, mid, 0.076, 0.078, head - bottom, trim)
    if (shutters && outer) {
      const width = Math.min(0.295, pitch * 0.5 - side - 0.14),
        p = u + k * (0.1 + width * 0.5)
      flat(p, mid, 0.055, width, head - bottom, paint)
      for (const y of [bottom + 0.16, head - 0.16])
        flat(p, y, 0.065, width, 0.058, iron)
    }
  }
  if (!tile) {
    flat(x, head + 0.061, 0.085, sill * 2, 0.122, trim)
    flat(x, (bottom + head) * 0.5, 0.032, 0.037, head - bottom, trim)
    flat(x, head - 0.435, 0.04, side * 2, 0.045, trim)
    for (const k of [-1, 1])
      flat(x + k * side * 0.5, head - 0.217, 0.035, 0.029, 0.432, trim)
  } else {
    const point = (i, offset) =>
      at(
        x + (side + offset) * Math.cos((i * Math.PI) / 8),
        head + (H * 0.143 + offset) * Math.sin((i * Math.PI) / 8),
        0.076,
      )
    for (let i = 0; i < 8; i++)
      shell.quad(
        point(i, 0),
        point(i + 1, 0),
        point(i + 1, 0.078),
        point(i, 0.078),
        trim,
      )
    flat(x, head, 0.037, side * 2, 0.06, paint)
  }
}

// A pair of tapered timber posts on battered stone bases, or thick stucco
// piers and a sloping pantile canopy. All dimensions are in facade space.
function porch(shell, axes, h, plan) {
  const { door: x, reach: d, half: r, trim, tile, portico, diamond, paint } = h
  const { at, box, flat } = axes
  const cover = plan.roof.color,
    eave = 2.53,
    peak = 2.95
  const landing = d - 0.27
  box(x, 0.069, d / 2, r * 2 - 0.28, 0.138, d, 0x928575)
  box(x, 0.21, landing / 2, r * 2 - 0.35, 0.145, landing, 0xb7a997)
  for (const k of [-1, 1]) {
    const u = x + k * (r - 0.35)
    box(
      u,
      0.56,
      landing - 0.185,
      0.325,
      0.74,
      0.327,
      tile ? plan.finish.wall : 0x826c58,
    )
    box(u, 0.949, landing - 0.185, 0.376, 0.084, 0.376, trim)
    const pt = (a, b, y, s) => at(u + a * s, y, landing - 0.185 + b * s)
    for (const [a, b] of [
      [-1, -1],
      [-1, 1],
      [1, 1],
      [1, -1],
    ]) {
      const low = tile ? 0.147 : 0.115,
        high = tile ? 0.147 : 0.075
      shell.quad(
        pt(a, b, 0.981, low),
        pt(b, -a, 0.981, low),
        pt(b, -a, eave, high),
        pt(a, b, eave, high),
        trim,
      )
    }
    box(u, 2.378, landing - 0.185, 0.32, 0.092, 0.317, trim)
  }
  box(x, eave - 0.081, d - 0.35, r * 2 - 0.21, 0.16, 0.41, trim)
  if (portico === 'gable') {
    const from = x - r,
      to = x + r,
      face = d - 0.153
    shell.tri(
      at(from, eave, face),
      at(to, eave, face),
      at(x, peak, face),
      plan.finish.wall,
    )
    for (const u of [from, to]) {
      shell.quad(
        at(u, eave),
        at(u, eave, d),
        at(x, peak, d),
        at(x, peak),
        cover,
      )
      shell.quad(
        at(u, eave, d),
        at(x, peak, d),
        at(x, peak - 0.089, d),
        at(u, eave - 0.089, d),
        trim,
      )
      box(
        u + (u < x ? 0.18 : -0.18),
        eave - 0.095,
        d - 0.065,
        0.123,
        0.115,
        0.13,
        paint,
      )
    }
    if (diamond) {
      const pane = (size, z, tone) =>
        shell.quad(
          at(x - size, 2.68, z),
          at(x, 2.68 - size, z),
          at(x + size, 2.68, z),
          at(x, 2.68 + size, z),
          tone,
        )
      pane(0.147, face + 0.011, trim)
      pane(0.094, face + 0.025, iron)
    } else
      for (let i = 0; i < 3; i++)
        flat(x, 2.614 + i * 0.057, face + 0.012, 0.46 - 0.11 * i, 0.029, shade)
  } else {
    shell.quad(
      at(x - r, eave, d),
      at(x + r, eave, d),
      at(x + r, peak),
      at(x - r, peak),
      cover,
    )
    flat(x, eave - 0.07, d - 0.013, 2 * r, 0.14, cover)
    for (const u of [x - r, x + r])
      shell.tri(at(u, eave), at(u, peak), at(u, eave, d), shade)
    if (tile) {
      // Lit side and shadow side of each terracotta roll.
      for (let i = 0; i < 14; i++) {
        const u = x + 2 * r * ((i + 0.5) / 14 - 0.5)
        for (const k of [-1, 1])
          shell.quad(
            at(u + k * 0.061, eave, d),
            at(u, eave + 0.036, d),
            at(u, peak + 0.036),
            at(u + k * 0.061, peak),
            cover,
          )
        shell.tri(
          at(u - 0.061, eave, d),
          at(u + 0.061, eave, d),
          at(u, eave + 0.036, d),
          cover,
        )
        flat(u, eave - 0.044, d, 0.067, 0.071, shade)
      }
    }
  }
}

function entry(shell, glass, axes, h) {
  const { at, flat, box } = axes,
    { door: x, trim, paint, tile } = h
  flat(x, 1.286, 0.019, 1.19, 2.208, trim)
  flat(x, 1.298, 0.033, 1.016, 2.046, iron)
  flat(x, 1.298, 0.054, 0.945, 1.99, paint)
  for (const k of [-1, 1]) {
    const p = x + k * 0.21
    flat(p, 0.898, 0.066, 0.378, 0.95, iron)
    flat(p, 0.904, 0.076, 0.335, 0.912, paint)
  }
  flat(x, 1.809, 0.067, 0.804, 0.726, trim)
  for (const k of [-1, 0, 1]) {
    const p = x + k * 0.25
    glass.quad(
      at(p - 0.105, 1.506, 0.083),
      at(p + 0.105, 1.506, 0.083),
      at(p + 0.105, 2.112, 0.083),
      at(p - 0.105, 2.112, 0.083),
      0x45555a,
    )
  }
  flat(x + 0.416, 1.252, 0.094, 0.067, 0.198, bronze)
  box(x + 0.389, 1.27, 0.121, 0.129, 0.035, 0.085, bronze)
  // Hooded enamel porch light and brass letter slot.
  const lamp = x - 0.77
  box(lamp, 1.93, 0.084, 0.176, 0.322, 0.168, iron)
  flat(lamp, 1.92, 0.18, 0.118, 0.224, tile ? 0xf5bc68 : 0xffdc9f)
  box(lamp, 2.108, 0.12, 0.224, 0.052, 0.24, iron)
  flat(x, 1.209, 0.088, 0.284, 0.075, bronze)
  flat(x, 1.203, 0.099, 0.25, 0.023, iron)
}

export function houseFront({ lot, plan, style, axes, shell, glass }) {
  if (!plan.roof || !Number.isFinite(lot.s)) return false
  const h = planHouseFront({
    lot,
    plan,
    style,
    routeDistance: project(lot.x, lot.z, lot.s, 550).d,
  })
  if (!h) return false
  const { door, pitch, entry: idx, count, trim } = h
  const { finish, face, top, levels } = plan
  const { at, flat, box, w } = axes
  const floor = top / levels
  // Keep the same family shader on either side of the porch. The one-based
  // floor index requests a regular residential opening in every bay.
  function run(i, n, j) {
    if (!n) return
    const l = i * pitch - w * 0.5,
      r = l + n * pitch,
      base = j * floor
    const start = shell.c.length
    shell.wall(
      at(l, base),
      at(l, base + floor),
      at(r, base + floor),
      at(r, base),
      finish,
      n,
      1,
      face.i + i,
      j + 1,
    )
    if (!j)
      for (let index = start; index < shell.c.length; index++) {
        // Match the contact wash on the immediately adjacent side wall.
        const vertex = index - (index % 3)
        if (shell.p[vertex + 1] <= axes.y + 0.01) shell.c[index] *= 0.67
      }
    for (let k = i; k < i + n; k++)
      casement(
        shell,
        axes,
        h,
        (k + 0.5) * pitch - w * 0.5,
        base,
        floor,
        finish.family,
        k === 0 || k === count - 1,
      )
  }
  run(0, idx, 0)
  run(idx + 1, count - idx - 1, 0)
  flat(door, floor * 0.5, 0, pitch, floor, finish.wall)
  if (levels === 2) run(0, count, 1)
  flat(0, 0.105, 0.012, w, 0.21, finish.cap)
  flat(0, 0.222, 0.02, w, 0.024, trim)
  box(0, top - 0.08, 0.1295, w, 0.158, 0.259, trim)
  for (const k of [-1, 1])
    flat(k * (w / 2 - 0.073), top / 2, 0.046, 0.146, top, trim)
  if (levels === 2) flat(0, floor, 0.044, w, 0.14, trim)
  entry(shell, glass ?? shell, axes, h)
  porch(shell, axes, h, plan)
  if (h.fretwork) spindlework(shell, axes, h, top)
  return true
}

// Painted Eastlake-inspired fretwork under the front gable. Silhouette
// cutouts, fan brackets and turned beads share the existing wall batch.
function spindlework(shell, { at, flat, w }, h, top) {
  const { half, door: x, reach, trim, fretwork: accent } = h
  const y = 2.36,
    z = reach - 0.197
  const radius = half - 0.35
  flat(x, y, z, 2 * radius, 0.065, accent)
  flat(x, y - 0.235, z, 2 * radius, 0.054, trim)
  const count = 2 * Math.floor(radius / 0.165)
  for (let i = 1; i < count; i++) {
    const u = x + ((i / count) * 2 - 1) * radius
    flat(u, y - 0.12, z, 0.032, 0.218, trim)
    const q = (a, b) => at(u + a, y - 0.12 + b, z + 0.013)
    shell.quad(q(0, -0.076), q(0.055, 0), q(0, 0.076), q(-0.055, 0), accent)
  }
  for (const k of [-1, 1]) {
    const col = x + k * radius
    for (let i = 0; i < 4; i++) {
      const u = col - k * (i + 0.5) * 0.088
      const d = 0.065 + (4 - i) ** 2 * 0.019
      flat(u, y - 0.261 - d * 0.5, z, 0.086, d, i % 2 === 1 ? accent : trim)
    }
    for (const level of [1.06, 1.13, 1.89, 2.26])
      flat(col, level, z - 0.138, 0.266, 0.046, accent)
    flat(k * (w / 2 - 0.073), top * 0.5, 0.054, 0.046, top - 0.14, accent)
  }
  flat(0, top - 0.185, 0.081, w, 0.052, accent)
  for (let i = 1; i < Math.floor(w / 0.5); i++)
    flat(
      (i / Math.floor(w / 0.5) - 0.5) * w,
      top - 0.238,
      0.092,
      0.096,
      0.155,
      trim,
    )
}
