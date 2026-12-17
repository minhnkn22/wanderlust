import * as T from 'three'
import { Batch, tau } from './geometry.js'
import { milled } from './textiles.js'

// Share the patio's scanned walnut and curved chair construction. Two batches
// per room, so additional settings cost vertices but no extra draw calls.
const veneer = milled('walnut', 1.5, 1.5, 0xffffff, 0.42)
veneer.vertexColors = true
veneer.side = T.DoubleSide
const finish = new T.MeshStandardMaterial({
  vertexColors: true,
  side: T.DoubleSide,
  roughness: 0.49,
  metalness: 0.12,
})
const brass = 0xd8a768,
  iron = 0x302824,
  linen = 0xffe3b5

function disc(batch, x, y, z, r, h, color, n) {
  const p = (i, height) => [
    x + r * Math.cos((tau * i) / n),
    height,
    z + r * Math.sin((tau * i) / n),
  ]
  for (let i = 0; i < n; i++) {
    const a = p(i, y),
      b = p(i + 1, y),
      c = p(i + 1, y - h),
      d = p(i, y - h)
    batch.tri([x, y, z], b, a, color)
    batch.quad(a, b, c, d, color)
    batch.tri([x, y - h, z], d, c, color)
  }
}

function chair(frame, x, z, sign, accent, wood) {
  // Brass shoes, raked legs and a round piped cushion.
  for (const s of [-1, 1]) {
    for (const f of [-1, 1]) {
      const foot = [x + s * 0.19, 0.034, z + f * 0.192]
      frame.pole([foot[0], 0, foot[2]], foot, 0.012, 0.013, brass)
      frame.pole(
        foot,
        [x + s * 0.134, 0.419, z + f * 0.132],
        0.013,
        0.021,
        wood,
      )
    }
    frame.pole(
      [x + s * 0.159, 0.4, z + sign * 0.143],
      [x + s * 0.159, 0.869, z + sign * 0.201],
      0.018,
      0.016,
      wood,
    )
  }
  disc(frame, x, 0.425, z, 0.242, 0.032, wood, 24)
  disc(frame, x, 0.46, z, 0.233, 0.035, accent, 24)
  frame.pole([x, 0.431, z], [x, 0.436, z], 0.235, 0.235, linen, 24)

  // Bent back with woven twill panel, bound at both edges.
  const at = (i, h) => {
    const u = i / 6 - 1
    return [
      x + 0.231 * u,
      h,
      z + sign * (0.124 + 0.116 * (1 - u * u) + 0.1 * (h - 0.66)),
    ]
  }
  for (let i = 0; i < 12; i++) {
    for (let row = 0; row < 10; row++) {
      const y = 0.674 + row * 0.019
      frame.quad(
        at(i, y),
        at(i + 1, y),
        at(i + 1, y + 0.019),
        at(i, y + 0.019),
        (i + row) % 6 < 3 ? accent : linen,
      )
    }
    for (const y of [0.674, 0.864])
      frame.pole(at(i, y), at(i + 1, y), 0.018, 0.018, wood, 6)
  }
  for (const i of [0, 12])
    frame.pole(at(i, 0.66), at(i, 0.879), 0.015, 0.015, wood)
}

function budVase(frame, x, y, z, accent) {
  frame.pole([x, y, z], [x, y + 0.086, z], 0.039, 0.056, linen, 14)
  frame.pole([x, y + 0.086, z], [x, y + 0.129, z], 0.056, 0.026, accent, 14)
  frame.pole([x, y + 0.129, z], [x, y + 0.154, z], 0.026, 0.026, linen, 14)
  disc(frame, x, y + 0.157, z, 0.028, 0.005, brass, 14)
  for (let i = 0; i < 5; i++) {
    const a = i * 2.4,
      dx = Math.cos(a),
      dz = Math.sin(a)
    const point = (s, r = 0) => [
      x + dx * s - dz * r,
      y + 0.15 + s * (1.3 + i * 0.23),
      z + dz * s + dx * r,
    ]
    frame.pole(point(0), point(0.071), 0.002, 0.001, 0x537348, 4)
    for (const side of [-1, 1])
      frame.quad(
        point(0.021),
        point(0.052, 0.017 * side),
        point(0.081, 0.02 * side),
        point(0.064, 0.003 * side),
        side > 0 ? 0x869656 : 0x456949,
      )
    frame.pole(point(0.068), point(0.076), 0.006, 0.014, 0xffb43c)
  }
}

export function coffeeTables(group, spec) {
  const { tables, chairOffset, tableHeight: h } = spec.room
  const frame = new Batch(),
    tops = new Batch()
  const tint = new T.Color(spec.wood).lerp(new T.Color(0xffeddb), 0.72)
  for (const [x, z] of tables) {
    disc(frame, x, 0.025, z, 0.285, 0.025, iron, 24)
    frame.pole([x, 0.025, z], [x, 0.074, z], 0.218, 0.049, iron, 20)
    frame.pole([x, 0.074, z], [x, h - 0.045, z], 0.05, 0.05, iron, 16)
    for (const y of [0.074, h - 0.11])
      frame.pole([x, y, z], [x, y + 0.017, z], 0.053, 0.053, brass, 16)
    disc(frame, x, h - 0.041, z, 0.218, 0.032, iron, 16)
    disc(tops, x, h, z, 0.51, 0.042, tint, 48)
    frame.pole([x, h - 0.035, z], [x, h - 0.028, z], 0.511, 0.511, brass, 48)
    // Keep the four service targets and the server's approach clear.
    budVase(frame, x + Math.sign(x || 1) * 0.382, h, z, spec.accent)
    for (const sign of [-1, 1])
      chair(frame, x, z + sign * chairOffset, sign, spec.accent, spec.wood)
  }
  frame.mesh(group, finish)
  const mesh = tops.mesh(group, veneer)
  if (!mesh) return
  const { position } = mesh.geometry.attributes
  const uv = []
  for (let i = 0; i < position.count; i++)
    uv.push(position.getX(i), position.getZ(i) + position.getY(i))
  mesh.geometry.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
}
