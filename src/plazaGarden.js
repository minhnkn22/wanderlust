// One raised island in plaza-local metres, +Y up. The long seat walls
// run parallel to Z. The caller owns paving, placement and interaction.
import * as T from 'three'
import { Batch, rand, tau } from './geometry.js'
import { palmGrove } from './palms.js'
import { grove } from './chaparral.js'
import { agave } from './agave.js'
import { plazaGardenSeats } from './builder/gardenSeats.js'
export { plazaGardenSeats }

const sides = [-1, 1]
const soil = 0.324
const soft = new T.MeshBasicMaterial({
  color: 0x160f09,
  vertexColors: true,
  transparent: true,
  depthWrite: false,
  side: T.DoubleSide,
  forceSinglePass: true,
})

// Recessed base, running bond masonry, glaze and a bevelled stone cap.
// The outline is shared by the shade strip and all courses, including
// the mitres on the returns. Depth grows toward the growing medium.
function masonry(group, m, { width, length, low, seed }) {
  const dice = rand(seed ^ 1925235)
  const pos = [],
    rgba = []
  const brick = [0xa26756, 0xad705d, 0xad745e, 0x965c4b, 0xb17965, 0xb27a5e]
  const rock = [0xdcc8aa, 0xd5bfa6, 0xe1ceba, 0xd3bfa7]
  const pick = (colors) => colors[Math.floor(dice() * colors.length)]
  const stone = rand(seed ^ 46512)
  const outlines = new Map()
  function ring(d) {
    if (outlines.has(d)) return outlines.get(d)
    const x = width * 0.5 - 0.126 - d,
      z = length * 0.5 - 0.126 - d,
      c = 0.54 - (2 - Math.SQRT2) * d
    const corners = [
      [-x + c, -z],
      [x - c, -z],
      [x, -z + c],
      [x, z - c],
      [x - c, z],
      [-x + c, z],
      [-x, z - c],
      [-x, -z + c],
    ]
    outlines.set(d, corners)
    return corners
  }
  for (let i = 0; i < 8; i++) {
    const j = (i + 1) % 8
    const [x, z] = ring(0)[i],
      [u, v] = ring(0)[j]
    const span = Math.hypot(x - u, z - v)
    const at = (y, d, t) => {
      const r = ring(d),
        a = r[i],
        b = r[j]
      return [a[0] + (b[0] - a[0]) * t, y, a[1] + (b[1] - a[1]) * t]
    }
    function band(h0, d0, h1, d1, color, left = 0, right = 1) {
      m.quad(
        at(h0, d0, left),
        at(h0, d0, right),
        at(h1, d1, right),
        at(h1, d1, left),
        color,
      )
    }
    function course(y0, y1, d, step, offset, palette) {
      const count = Math.max(1, Math.round(span / step))
      const gap = 0.004 / span
      for (let n = offset ? -1 : 0; n < count; n++) {
        const a = Math.max(0, (n + offset) / count) + gap,
          b = Math.min(1, (n + 1 + offset) / count) - gap
        const tone = pick(palette)
        band(y0, d, y1, d, tone, a, b)
      }
    }
    // Vertex alpha falls off across a footprint sized skirt. It never
    // writes depth on the surrounding pedestrian surface.
    for (const [d0, d1, a, b] of [
      [0.048, -0.012, 0.74, 0.34],
      [-0.012, -0.126, 0.34, 0],
    ]) {
      for (const k of [0, 1, 2, 0, 2, 3]) {
        pos.push(...at(0.005, k < 2 ? d0 : d1, k === 1 || k === 2 ? 1 : 0))
        rgba.push(1, 1, 1, k < 2 ? a : b)
      }
    }
    band(0, 0.038, 0.042, 0.038, 0x493c32)
    band(0.042, 0.038, 0.046, 0.006, 0x6c5748)
    band(0.046, 0.006, 0.279, 0.006, low ? 0xa66c55 : 0x73594b)
    if (!low)
      for (let k = 0; k < 3; k++) {
        const y = 0.047 + k * 0.077
        course(y, y + 0.071, 0, 0.327, (k % 2) * 0.5, brick)
      }
    band(0.279, 0.006, 0.31, 0.006, 0x365454)
    if (!low)
      course(
        0.281,
        0.306,
        -0.003,
        0.176,
        0,
        [0x548b8e, 0x327272, 0x346366, 0x608884],
      )
    band(0.31, 0.006, 0.324, -0.038, 0x8c7561)
    band(0.324, -0.038, 0.381, -0.038, 0xc6b396)
    band(0.381, -0.038, 0.392, -0.024, 0xe7d6c2)
    const inner = 0.458,
      count = Math.ceil(span / 1.33)
    for (let k = 0; k < count; k++) {
      const a = k / count,
        b = (k + 1) / count,
        gap = 0.006 / span
      band(
        0.392,
        -0.024,
        0.392,
        inner,
        rock[Math.floor(stone() * rock.length)],
        a,
        b - gap,
      )
      band(0.392, -0.024, 0.392, inner, 0x81766c, b - gap, b)
    }
    band(0.392, inner, 0.38, inner + 0.012, 0xc5af94)
    band(0.38, inner + 0.012, soil - 0.015, inner + 0.012, 0x78634c)
    m.tri([0, soil, 0], at(soil, inner, 0), at(soil, inner, 1), 0x584436)
  }
  const g = new T.BufferGeometry()
  g.setAttribute('position', new T.Float32BufferAttribute(pos, 3))
  g.setAttribute('color', new T.Float32BufferAttribute(rgba, 4))
  const skirt = new T.Mesh(g, soft)
  skirt.name = 'Planter contact'
  group.add(skirt)
}

function timber(m, seat, r, low) {
  const { x, y, z } = seat
  const length = 2.78
  const tones = [0x995737, 0xb07149, 0x9a5835, 0xae6940, 0xc17f4f]
  m.box(x, 0.403, z, 0.466, 0.022, length - 0.062, 0x433026)
  const grain = rand(Math.floor(r() * 4294967296))
  for (let i = -2; i <= 2; i++) {
    const u = x + i * 0.098
    const tone = tones[Math.floor(r() * tones.length)]
    m.box(u, y - 0.023, z, 0.091, 0.046, length, tone)
    if (low) continue
    // Shallow end grain, countersunk fasteners and tapered heartwood.
    for (const s of sides) {
      const a = z + s * (length / 2 - 0.111)
      const p = [u, y + 0.001, a]
      for (let k = 0; k < 6; k++) {
        const corner = (j) => [
          u + 0.009 * Math.sin((j * tau) / 6),
          y + 0.001,
          a + 0.009 * Math.cos((j * tau) / 6),
        ]
        m.tri(p, corner(k), corner(k + 1), k > 2 ? 0x877668 : 0x504844)
      }
      m.quad(
        [u - 0.045, y - 0.046, z + s * 1.391],
        [u + 0.045, y - 0.046, z + s * 1.391],
        [u + 0.045, y, z + s * 1.391],
        [u - 0.045, y, z + s * 1.391],
        0x895034,
      )
    }
    for (let k = 0; k < 5; k++) {
      const axis = u + (grain() - 0.5) * 0.074,
        a = z - 1.24 + grain() * 1.9
      m.tri(
        [axis - 0.001, y + 0.0006, a],
        [axis + 0.003, y + 0.0006, a + 0.054],
        [axis + 0.004, y + 0.0006, a + 0.13 + grain() * 0.43],
        k % 2 ? 0xbd8358 : 0x885037,
      )
    }
  }
}

// Soil shading is baked into one triangle fan per root cluster.
function hollow(m, x, z, radius) {
  const p = (i) => [
    x + radius * Math.cos((i * tau) / 9),
    soil + 0.002,
    z + radius * Math.sin((i * tau) / 9),
  ]
  for (let i = 0; i < 9; i++) {
    const start = m.c.length
    m.tri([x, soil + 0.003, z], p(i), p(i + 1), 0x584436)
    for (let j = 0; j < 3; j++) m.c[start + j] *= 0.16
  }
}

// Tall aloe racemes rise through low clusters of grasses. The shaded
// lower florets span a wider arc than the yellow buds at the tip.
function raceme(m, x, z, r, low, orange) {
  const height = 0.56 + r() * 0.43,
    angle = r() * tau
  const point = (h, d = 0, a = 0) => [
    x + 0.18 * h * Math.cos(angle) + Math.cos(a) * d,
    soil + h,
    z + 0.18 * h * Math.sin(angle) + Math.sin(a) * d,
  ]
  m.pole(point(0), point(height), 0.008, 0.004, 0x647243, 3)
  const count = low ? 8 : 15
  for (let k = 0; k < count; k++) {
    const f = k / count,
      a = k * 2.4 + angle
    const h = height - 0.22 + f * 0.22,
      w = 0.071 - 0.04 * f
    const end = point(h - 0.019 + 0.08 * f, w, a)
    const left = point(h + 0.008, w * 0.74, a - 0.33)
    const right = point(h + 0.008, w * 0.74, a + 0.33)
    const tone = orange
      ? f < 0.68
        ? 0xf25a29
        : 0xffb52f
      : f < 0.74
        ? 0x985598
        : 0xe5b2d0
    m.tri(point(h), left, end, tone)
    m.tri(point(h), end, right, tone)
    if (!low) m.tri(left, right, end, orange ? 0xff954a : 0xc97aba)
  }
}

function planting(group, m, { width, length, seed, low }) {
  const palm = palmGrove(group, rand(seed ^ 326643))
  const foliage = grove(group, rand(seed ^ 37823))
  const r = rand(seed ^ 672812)
  const trees = Math.max(1, Math.round(length / 7.8))
  const root = []
  for (let i = 0; i < trees; i++) {
    const z = length * ((i + 0.5) / trees - 0.5)
    const x = (r() - 0.5) * (width - 2.8) * 0.42
    palm.palm(x, z, 8.9 + r() * 3.94, soil)
    hollow(m, x, z, 0.74)
    root.push([x, z])
  }
  palm.build()
  const rows = Math.max(3, Math.round((length - 1.65) / 1.72))
  const poses = []
  const colors = rand(seed ^ 13846)
  const count = Math.round((length - 1.9) / 0.51)
  for (const side of sides) {
    // A mature shrub border at the centre, rushes at the hard edges.
    for (let j = 0; j < count; j++) {
      const z = (length - 2.08) * ((j + 0.22 + 0.56 * r()) / count - 0.5)
      const x = side * (width * 0.5 - 1.005 - 0.095 * r())
      foliage.at(x, soil - 0.044, z, 0.22 + 0.057 * r(), 0.75 + 0.24 * r(), 5)
      if (j % 2 === 0 || width > 4.6) {
        const p = side * (0.11 + 0.64 * r()) * (width * 0.5 - 1.47)
        const h = 0.53 + 0.47 * r()
        if (root.every(([a, b]) => Math.hypot(p - a, z - b) > 0.35))
          foliage.at(p, soil - 0.075, z, h, 0.6 + 0.32 * r(), 4)
      }
    }
    for (let j = 0; j < rows; j++) {
      const z = (length - 2.12) * ((j + 0.26 + 0.43 * r()) / rows - 0.5)
      const x = side * (width * 0.5 - 1.15 - 0.1 * r())
      const scale = 0.305 + 0.153 * r(),
        yaw = r() * tau
      const aloe = (j + (side > 0 ? 1 : 0)) % 2 === 0
      if (aloe) {
        poses.push({ x, z, yaw, scale })
        hollow(m, x, z, scale * 1.12)
      } else {
        foliage.at(x, soil - 0.072, z, 0.52 + 0.11 * r(), 0.92, 4)
      }
      const orange = aloe || colors() > 0.6
      const flowers = rand(Math.floor(colors() * 4294967296))
      const spray = low ? 2 : 4
      for (let k = 0; k < spray; k++) {
        const a = 2.4 * k
        raceme(
          m,
          x + 0.129 * Math.cos(a),
          z + 0.17 * Math.sin(a),
          flowers,
          low,
          orange,
        )
      }
    }
  }
  foliage.build()
  const plants = new T.InstancedMesh(agave.g, agave.mat, poses.length)
  plants.castShadow = plants.receiveShadow = true
  plants.name = 'Spiral agaves'
  const pose = new T.Object3D()
  for (const [index, { x, z, yaw, scale }] of poses.entries()) {
    pose.position.set(x, soil, z)
    pose.rotation.y = yaw
    pose.scale.setScalar(scale)
    pose.updateMatrix()
    plants.setMatrixAt(index, pose.matrix)
  }
  group.add(plants)
}

export function plazaGarden(group, { length, width, seed = 1, low = false }) {
  const options = { length, width, seed, low }
  const seats = plazaGardenSeats(options)
  if (!Number.isSafeInteger(seed))
    throw new TypeError('Garden seed must be an integer')
  const mesh = new Batch()
  masonry(group, mesh, options)
  const r = rand(seed ^ 98357)
  for (const seat of seats) timber(mesh, seat, r, low)
  planting(group, mesh, options)
  mesh.mesh(group).name = 'Glazed seat wall'
  return seats
}
