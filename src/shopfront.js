import { gallery } from './homeFront.js'
import * as T from 'three'
import { Batch, paint } from './geometry.js'
import pack from './builder/shopfronts.json' with { type: 'json' }

// Original hand-lettered fascias. One canvas across all cells, with enough
// gutter for mipmaps. Enlarged initial on the right doubles as a blade sign.
const tile = 384,
  height = 96,
  cols = 2
const signs = [...pack.tenants, ...(pack.reserved ?? [])]
const rows = Math.ceil(signs.length / cols)
let boards
function atlas() {
  const map = paint(tile * cols, height * rows, (c) => {
    signs.forEach(([, title, subtitle, bg, ink, font], i) => {
      c.save()
      c.translate((i % cols) * tile, Math.floor(i / cols) * height)
      c.fillStyle = bg
      c.fillRect(0, 0, tile, height)
      c.fillStyle = c.strokeStyle = ink
      c.lineWidth = 1.5
      if (font !== 'heavy') c.strokeRect(9, 10, 271, 76)
      c.font =
        font === 'script'
          ? 'italic bold 49px Georgia, serif'
          : font === 'heavy'
            ? '900 42px Arial,sans-serif'
            : 'bold 39px Georgia,serif'
      c.textAlign = 'center'
      c.fillText(title, 144, 54, 245)
      c.font = 'bold 12px Arial,sans-serif'
      c.fillText(subtitle.split('').join(' '), 144, 74, 236)
      c.beginPath()
      c.arc(336, 48, 34, 0, Math.PI * 2)
      c.stroke()
      c.font = 'italic bold 50px Georgia,serif'
      c.fillText(title[0], 334, 64, 50)
      c.restore()
    })
  })
  map.anisotropy = 4
  return new T.MeshLambertMaterial({ map, side: T.DoubleSide })
}

export class Lettering extends Batch {
  uv = []
  label(id, blade, a, b, c, d) {
    const x = (id % cols) * tile + (blade ? 293 : 5),
      y = Math.floor(id / cols) * height
    const l = x / (cols * tile),
      r = (x + (blade ? 86 : 279)) / (cols * tile)
    const v = 1 - (y + 91) / (rows * height),
      t = 1 - (y + 5) / (rows * height)
    this.quad(a, b, c, d, 0xffffff)
    this.uv.push(l, v, l, t, r, t, l, v, r, t, r, v)
  }
  flush(group) {
    if (!this.p.length) return
    boards ??= atlas()
    const m = this.mesh(group, boards, false)
    m.geometry.setAttribute('uv', new T.Float32BufferAttribute(this.uv, 2))
    this.uv = []
    return m
  }
}

const color = (x) => parseInt(x.slice(1), 16)
// Local u is the viewer's right on either winding. Positive d projects
// toward the sidewalk. Above-door fittings leave 2.22 m of clear headroom.
export function shopfront(shell, glass, letters, face, shops, h, finish) {
  const { x, y: datum = 0, z, s, c, side, w } = face
  const p = (u, y, v) => [
    x + (-u * c + v * s) * side,
    y + datum,
    z + (-u * s - v * c) * side,
  ]
  const box = (u, y, v, a, b, d, col) =>
    shell.box(...p(u, y, v), a, b, d, col, Math.atan2(-s, c))
  const panel = (batch, u, a, b, t, d, col) =>
    batch.quad(p(u, b, d), p(u, t, d), p(a, t, d), p(a, b, d), col)
  const { level, upper, units } = shops
  if (upper && h > level + 0.8)
    shell.wall(
      p(-w / 2, level, 0),
      p(-w / 2, h, 0),
      p(w / 2, h, 0),
      p(w / 2, level, 0),
      finish,
      Math.max(1, Math.round(w / finish.pitch)),
      upper,
      face.i,
      1,
    )
  else if (h > level) panel(shell, -w / 2, w / 2, level, h, 0, finish.wall)
  if (shops.opening) {
    const { width, height } = shops.opening,
      half = width * 0.5
    panel(shell, -w * 0.5, -half, 0, level, 0, finish.wall)
    panel(shell, half, w * 0.5, 0, level, 0, finish.wall)
    if (level > height) panel(shell, -half, half, height, level, 0, finish.wall)
    for (const side of [-1, 1])
      box(
        side * (half + 0.09),
        level * 0.5,
        0.04,
        0.18,
        level,
        0.19,
        finish.cap,
      )
  } else panel(shell, -w / 2, w / 2, 0, level, 0, finish.wall)
  box(0, h - 0.075, 0.07, w + 0.3, 0.176, 0.45, finish.cap)
  // Modulate long hotel and apartment blocks with projected upper decks.
  if (upper >= 2 && finish.family === 'court' && w > 11 && finish.seed % 2) {
    const span = Math.min(4.5, w * 0.37)
    for (let j = 0; j < Math.min(upper, 3); j++)
      gallery(
        shell,
        p,
        -span,
        span,
        level + 0.12 + (j * (h - level)) / upper,
        0xe3ded2,
        finish.cap,
      )
    for (const x of [-span, span])
      box(x, level + (h - level) * 0.5, 0.52, 0.31, h - level, 1.12, 0xe3ded2)
  }
  for (const { center: u, size: L, id, bg, ink, awn, stripe, type } of units) {
    const accent = color(bg),
      text = color(ink)
    const a = u - L * 0.5 + 0.19,
      b = u + L * 0.5 - 0.19
    const top = level - 0.86,
      base = 0.24
    const entry = a + 1.38
    const frame = id % 2 ? 0x313539 : 0x4a4035
    panel(shell, a - 0.08, b + 0.08, 0.01, top + 0.16, 0.018, frame)
    box(
      u,
      level - 0.412,
      0.077,
      L - 0.045,
      0.795,
      0.193,
      id % 2 ? accent : 0xe9ddc5,
    )
    box(u, top + 0.042, 0.19, L - 0.08, 0.104, 0.32, frame)
    box(u, level - 0.019, 0.114, L - 0.04, 0.062, 0.28, text)
    const t = level - 0.397,
      span = Math.min(2.04, L * 0.409)
    letters.label(
      id,
      false,
      p(u - span, t - 0.35, 0.18),
      p(u - span, t + 0.35, 0.18),
      p(u + span, t + 0.35, 0.18),
      p(u + span, t - 0.35, 0.18),
    )
    // Tall glazed doors, a kick plate and deep transoms.
    for (const side of [-1, 1])
      box(entry + side * 0.621, top * 0.5, 0.091, 0.082, top, 0.13, frame)
    panel(
      glass,
      entry - 0.59,
      entry + 0.59,
      0.112,
      top - 0.046,
      0.084,
      0xadb4b2,
    )
    letters.label(
      id,
      true,
      p(entry - 0.204, 1.24, 0.101),
      p(entry - 0.204, 1.648, 0.101),
      p(entry + 0.204, 1.648, 0.101),
      p(entry + 0.204, 1.24, 0.101),
    )
    box(entry, 0.103, 0.11, 1.2, 0.151, 0.07, frame)
    box(entry + 0.46, 1.117, 0.177, 0.04, 0.42, 0.064, 0xd6bd8f)
    const bays = [
      [a, entry - 0.67],
      [entry + 0.67, b],
    ]
    for (const [left, right] of bays) {
      const width = right - left
      if (width < 0.14) continue
      const middle = (left + right) / 2
      panel(glass, left, right, base, top - 0.046, 0.062, 0xcdcec3)
      box(middle, base * 0.5, 0.076, width, base, 0.2, finish.cap)
      box(middle, base, 0.12, width + 0.06, 0.063, 0.24, 0xe5d9c4)
      const n = Math.round(width / 1.6)
      if (type === 'retail' && n > 1) {
        const center = right - (width * 0.5) / n
        const side = Math.min(0.53, (width * 0.413) / n)
        letters.label(
          id,
          false,
          p(center - side, 0.55, 0.095),
          p(center - side, 0.925, 0.095),
          p(center + side, 0.925, 0.095),
          p(center + side, 0.55, 0.095),
        )
      }
      for (let k = 1; k < n; k++)
        box(
          left + (width * k) / n,
          (top + base) / 2,
          0.091,
          0.061,
          top - base,
          0.127,
          frame,
        )
    }
    box(u, top - 0.423, 0.09, L - 0.35, 0.06, 0.124, frame)
    for (const j of [a, b])
      box(
        j,
        level * 0.5,
        0.105,
        0.19,
        level,
        0.233,
        id % 3 ? finish.wall : accent,
      )
    if (awn) {
      const bottom = Math.max(2.45, top - 0.225),
        width = b - a - 0.23
      const n = stripe ? Math.max(5, Math.floor(width / 0.32)) : 1
      for (let k = 0; k < n; k++) {
        const start = a + 0.115 + (k * width) / n,
          end = start + width / n
        const cloth = stripe && k % 2 ? text : accent
        shell.quad(
          p(start, top + 0.132, 0.134),
          p(end, top + 0.132, 0.134),
          p(end, bottom, 1.01),
          p(start, bottom, 1.01),
          cloth,
        )
        panel(shell, start, end, bottom - 0.166, bottom, 1.01, cloth)
      }
      for (const k of [a + 0.115, b - 0.115])
        shell.tri(
          p(k, top + 0.132, 0.134),
          p(k, bottom, 1.01),
          p(k, bottom, 0.134),
          accent,
        )
    } else if (type === 'retail') {
      const y = level - 0.583
      box(b - 0.128, y + 0.358, 0.641, 0.064, 0.05, 1.16, frame)
      box(b - 0.128, y, 0.809, 0.085, 0.616, 0.616, accent)
      for (const d of [-1, 1]) {
        const x = b - 0.128 + d * 0.045
        const A = 0.809 + d * 0.302,
          B = 0.809 - d * 0.302
        letters.label(
          id,
          true,
          p(x, y - 0.302, A),
          p(x, y + 0.302, A),
          p(x, y + 0.302, B),
          p(x, y - 0.302, B),
        )
      }
    }
  }
}
