import pack from './builder/facades.json' with { type: 'json' }
import { rand } from './geometry.js'

// Stable per footprint. A reordered sector and a district LOD change must
// agree on the finish, window rhythm and occupied rooms.
export function elevation(
  x,
  z,
  {
    district,
    chapter,
    land = chapter?.[2],
    warehouse = false,
    family: preferred,
  } = {},
  data = pack,
) {
  const family = warehouse
    ? 'steel'
    : (preferred ??
      data.district[district] ??
      data.chapters[chapter?.[3]] ??
      data.land[land] ??
      'court')
  const def = data.families[family]
  const rng = rand(
    Math.imul(Math.round(x * 10), 73856093) ^
      Math.imul(Math.round(z * 10), 19349663),
  )
  const tint = (colors) =>
    parseInt(colors[Math.floor(rng() * colors.length)].slice(1), 16)
  const style = {
    family,
    pitch: def.pitch * (0.91 + 0.18 * rng()),
    seed: 1 + Math.floor(rng() * 30000),
    wall: tint(def.walls),
    cap: tint(def.caps),
    awning: tint(def.awnings),
    surface: def.surface,
    roof: def.roof,
  }
  // Drawn last, so packs without masonry keep every earlier choice.
  const m = def.masonry
  // The family colour stays on trim, returns and porches; face is the
  // colour of the walls that carry the masonry surface.
  if (m && rng() < m.share) {
    style.face = tint(m.walls)
    style.surface = m.surface
  }
  return style
}
// Roof planes carry the family's roof surface where the batch supports it.
const cover = (shell, a, b, c, d, style) =>
  shell.roof ? shell.roof(a, b, c, d, style) : shell.quad(a, b, c, d, style.cap)

// Edge coordinates run from 0 to 1 along the wall, with height and outward
// offset in metres. Detail above head height stays outside the walking plane.
export function streetTrim(shell, point, L, h, floors, style) {
  if (L < 5 || h < 3) return
  const { family, cap, wall, awning, seed } = style
  const band = (a, b, y, H, reach, c) => {
    const A = point(a, y, reach),
      B = point(b, y, reach),
      C = point(b, H, reach),
      D = point(a, H, reach)
    shell.quad(A, B, C, D, c)
    shell.quad(A, point(a, y, 0), point(b, y, 0), B, c)
    shell.quad(D, C, point(b, H, 0), point(a, H, 0), c)
    shell.quad(A, D, point(a, H, 0), point(a, y, 0), c)
    shell.quad(B, point(b, y, 0), point(b, H, 0), C, c)
  }
  if (family === 'sash' && floors >= 2 && floors <= 6 && h / floors > 2.45) {
    // Three-sided oriels with glazing across the chamfers. The vertical
    // pattern starts a storey up so no bay blocks the sidewalk.
    const count = Math.min(5, Math.max(1, Math.round(L / 6)))
    const y = h / floors,
      top = h - 0.17
    for (let i = 0; i < count; i++) {
      const center = (i + 0.5) / count,
        w = Math.min(2.35, (0.41 * L) / count) / L
      const pts = [
        [center - w, 0],
        [center - w * 0.52, 0.78],
        [center + w * 0.52, 0.78],
        [center + w, 0],
      ]
      for (let j = 1; j < 4; j++) {
        const [a, r] = pts[j - 1],
          [b, s] = pts[j]
        shell.wall(
          point(a, y, r),
          point(a, top, r),
          point(b, top, s),
          point(b, y, s),
          style,
          1,
          floors - 1,
          2 + i * 3 + j,
          1,
        )
      }
      const capAt = (v) => pts.map(([u, r]) => point(u, v, r))
      shell.quad(...capAt(y), cap)
      shell.quad(...capAt(top), cap)
    }
    band(0, 1, h - 0.17, h + 0.05, 0.89, wall)
    band(0, 1, h - 0.31, h - 0.23, 0.82, cap)
    return
  }
  if (family === 'tile') {
    // A short clay-tile apron above a deep plaster return.
    cover(
      shell,
      point(0, h - 0.56, 0.54),
      point(1, h - 0.56, 0.54),
      point(1, h, 0.01),
      point(0, h, 0.01),
      style,
    )
    band(0, 1, h - 0.7, h - 0.56, 0.55, 0x634536)
    for (const u of [0, 1])
      shell.tri(
        point(u, h - 0.56, 0.54),
        point(u, h - 0.56, 0),
        point(u, h, 0),
        wall,
      )
  } else band(0, 1, h - 0.17, h + 0.04, 0.32, cap)
  const y = Math.min(3, (h / floors) * 0.83)
  if (y < 2.32 || seed % 4 === 0 || family === 'tile') return
  // Segmented folded canvas canopies, a narrow valance and dark soffit.
  const n = Math.min(6, Math.max(1, Math.round(L / 6)))
  for (let j = 0; j < n; j++) {
    const a = (j + 0.1) / n,
      b = (j + 0.9) / n
    shell.quad(
      point(a, y, 1),
      point(b, y, 1),
      point(b, y + 0.39, 0),
      point(a, y + 0.39, 0),
      awning,
    )
    shell.quad(
      point(a, y, 1),
      point(b, y, 1),
      point(b, y - 0.16, 1),
      point(a, y - 0.16, 1),
      awning,
    )
    for (const u of [a, b])
      shell.tri(point(u, y, 1), point(u, y, 0), point(u, y + 0.39, 0), awning)
  }
}

// A two-pitch roof follows the long sides of a near-rectangular survey ring.
// Complex or skewed outlines keep their triangulated cap.
export function gable(shell, points, style) {
  if (points.length !== 4) return false
  const p = points.slice()
  const length = ([x, , z], [u, , v]) => Math.hypot(x - u, z - v)
  if (length(p[0], p[1]) < length(p[1], p[2])) p.push(p.shift())
  const [a, b, c, d] = p
  const width = length(a, b),
    span = length(a, d)
  if (
    span < 3 ||
    Math.abs(length(c, d) - width) > 0.18 * width ||
    Math.abs(length(b, c) - span) > 0.18 * span ||
    Math.abs(length(a, c) - length(b, d)) > 0.4 * span
  )
    return false
  const rise = Math.min(2.28, (style.family === 'steel' ? 0.074 : 0.15) * span)
  const crest = ([x, y, z], [u, , v]) => [(x + u) / 2, y + rise, (z + v) / 2]
  const A = crest(a, d),
    B = crest(b, c)
  shell.tri(a, d, A, style.wall)
  shell.tri(c, b, B, style.wall)
  cover(shell, a, b, B, A, style)
  cover(shell, c, d, A, B, style)
  return true
}
