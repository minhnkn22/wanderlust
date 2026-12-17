import { Batch, rand } from './geometry.js'
import { grove } from './chaparral.js'
import { townLots } from './townBlocks.js'
import { gardenIndex, gardenPoint } from './builder/lotGardens.js'

// One group at each building cell. Materials and atlas belong to the
// existing vegetation system. The two batches live with the near facade.
const none = new Set()
const byExclusions = new WeakMap()
export function lotGardens({ group, lots, exclude = none, low = false }) {
  if (!byExclusions.has(exclude))
    byExclusions.set(exclude, gardenIndex(townLots, exclude))
  const frames = lots.flatMap(byExclusions.get(exclude))
  if (!frames.length) return
  const m = new Batch()
  let dice
  const plants = grove(group, () => dice(), true)
  for (const frame of frames) {
    dice = rand(frame.seed)
    dressGarden(m, plants, frame, low)
  }
  plants.build()
  // Keep edging, seams and petal detail legible this far from the origin.
  const x = Math.floor(m.p[0]),
    z = Math.floor(m.p[2])
  for (let i = 0; i < m.p.length; i += 3) {
    m.p[i] -= x
    m.p[i + 2] -= z
  }
  const mesh = m.mesh(group)
  if (mesh) {
    mesh.position.set(x, 0, z)
    mesh.name = 'Front gardens'
  }
}

// Recess the mulch under each crown. The falloff stays attached to the
// planted material and never masks the walk, even on a steep street.
function soil(m, p, l, r, a, b, color) {
  const corner = [
    p(l, a, 0.165),
    p(l, b, 0.165),
    p(r, b, 0.165),
    p(r, a, 0.165),
  ]
  const center = p((l + r) * 0.5, (a + b) * 0.5, 0.169)
  for (let j = 0; j < 4; j++) {
    const i = m.c.length
    m.tri(center, corner[j], corner[(j + 1) % 4], color)
    for (let k = i; k < i + 3; k++) m.c[k] *= 0.285
  }
}
function rim(m, p, x0, z0, x1, z1, color) {
  const u = ((z0 - z1) * 0.085) / Math.hypot(x1 - x0, z1 - z0)
  const v = ((x1 - x0) * 0.085) / Math.hypot(x1 - x0, z1 - z0)
  const a = p(x0, z0, 0.206),
    b = p(x1, z1, 0.206)
  const c = p(x1 + u, z1 + v, 0.206),
    d = p(x0 + u, z0 + v, 0.206)
  m.quad(a, b, c, d, color)
  m.quad(a, b, p(x1, z1, -0.83), p(x0, z0, -0.83), 0x8f826e)
  m.quad(c, d, p(x0 + u, z0 + v, 0.153), p(x1 + u, z1 + v, 0.153), 0x7b7161)
}

function rosette(m, p, u, v, h, r) {
  const base = p(u, v, 0.162)
  const start = r() * 6.28
  for (let i = 0; i < 14; i++) {
    const a = start + 2.4 * i,
      x = Math.cos(a),
      z = Math.sin(a)
    const t = i / 14
    const len = h * (1 - t * 0.74) * (0.71 + 0.22 * r())
    const at = (along, side, high) =>
      p(
        u + x * len * along - z * h * side,
        v + z * len * along + x * h * side,
        0.162 + h * high,
      )
    const tip = at(1, 0, 0.23 + 0.86 * t)
    const fold = at(0.53, 0, 0.24 + 0.36 * t)
    for (const side of [-1, 1]) {
      const shoulder = at(0.48, 0.127 * side, 0.185 + 0.35 * t)
      m.quad(base, shoulder, tip, fold, side < 0 ? 0x467259 : 0x79a782)
    }
  }
}
function spikes(m, p, u, v, r, tone) {
  for (let i = 0; i < 11; i++) {
    const a = i * 2.39
    const dx = 0.36 * Math.cos(a),
      dz = 0.36 * Math.sin(a)
    const h = 0.41 + r() * 0.37
    const a0 = p(u + dx * 0.31, v + dz * 0.31, 0.162)
    const a1 = p(u + dx * 0.83, v + dz * 0.83, h)
    const a2 = p(u + dx, v + dz, h + 0.13)
    m.tri(
      a0,
      p(u + dx * 0.61 - dz * 0.096, v + dz * 0.61 + dx * 0.096, h * 0.9),
      a1,
      i % 3 === 0 ? 0x92a44c : 0x47723a,
    )
    m.tri(
      a1,
      p(u + dx * 0.88 - dz * 0.12, v + dz * 0.88 + dx * 0.12, h + 0.017),
      a2,
      tone,
    )
    m.tri(
      a1,
      p(u + dx * 0.88 + dx * 0.084, v + dz * 0.88 + dz * 0.084, h + 0.078),
      a2,
      i % 4 === 2 ? 0xfed287 : tone,
    )
  }
}
export function dressGarden(m, plants, frame, low) {
  const p = (u, v, h) => gardenPoint(frame, u, v, h)
  for (const door of frame.walks) {
    const end = frame.depth(door)
    const l = door - 0.706,
      r = door + 0.706
    const count = Math.ceil((end - 2.46) / 1.32)
    for (let j = 0; j < count; j++) {
      const a = 2.46 + ((end - 2.46) * j) / count
      const b = 2.46 + ((end - 2.46) * (j + 1)) / count
      const ledge = (u, t, off) => p(u, t + frame.depth(u) - end, 0.099 + off)
      const l0 = j ? ledge(l, a, 0) : p(l, 2.46, 0.099)
      const r0 = j ? ledge(r, a, 0) : p(r, 2.46, 0.099)
      const l1 = ledge(l, b, 0),
        r1 = ledge(r, b, 0)
      m.quad(l0, l1, r1, r0, j % 3 === 0 ? 0xc7baaa : 0xccbfad)
      m.quad(l0, l1, ledge(l, b, -0.91), ledge(l, a, -0.91), 0x8e877e)
      m.quad(r0, r1, ledge(r, b, -0.91), ledge(r, a, -0.91), 0x8e877e)
      if (j + 1 < count)
        m.quad(
          ledge(l, b - 0.016, 0.006),
          ledge(l, b, 0.006),
          ledge(r, b, 0.006),
          ledge(r, b - 0.016, 0.006),
          0x827e72,
        )
    }
  }
  const { scheme } = frame
  for (const bed of frame.beds) {
    const { l, r, start: a, back: b, seed, tree } = bed
    const random = rand(seed)
    const w = r - l,
      d = b - a
    const concrete = seed % 3 ? 0xcabd9f : 0xb78b6a
    soil(m, p, l, r, a, b, scheme.mulch)
    rim(m, p, l, a, r, a, concrete)
    rim(m, p, r, a, r, b, concrete)
    rim(m, p, r, b, l, b, concrete)
    rim(m, p, l, b, l, a, concrete)
    const left = seed % 2 === 0
    if (tree) {
      const u = l + w * (left ? 0.32 : 0.68),
        v = a + d * 0.54
      plants.at(
        ...p(u, v, 0.05),
        3.85 + random() * 2.43,
        0.77 + random() * 0.22,
        scheme.tree,
      )
    }
    const count = Math.max(3, Math.round(w / 1.22))
    for (let j = 0; j < count; j++) {
      const u = l + (w * (j + 0.32 + random() * 0.36)) / count
      const v = b - d * (0.26 + random() * 0.22)
      plants.at(
        ...p(u, v, 0.055),
        0.66 + random() * 0.68,
        0.57 + random() * 0.36,
        4,
      )
      if (!low)
        plants.at(
          ...p(u, a + 0.28 + random() * 0.29, 0.104),
          0.24 + random() * 0.29,
          0.76,
          5,
        )
    }
    if (low) continue
    const hu = l + w * (left ? 0.71 : 0.29)
    rosette(m, p, hu, a + 0.48, 0.42 + random() * 0.31, random)
    spikes(m, p, l + w * (left ? 0.29 : 0.71), a + 0.43, random, scheme.flower)
    if (w > 5.8) {
      spikes(
        m,
        p,
        l + w * (left ? 0.48 : 0.52),
        a + 0.46,
        random,
        scheme.flower,
      )
      rosette(m, p, l + w * (left ? 0.14 : 0.86), a + 0.39, 0.39, random)
    }
  }
}
