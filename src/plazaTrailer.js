// Local metres, wheel contact at Y = 0. The hatch faces +Z.
// Body, menu and props are static. Service and the attendant belong to the site.
import * as T from 'three'
import { Batch, paint, plane, rand, tau } from './geometry.js'
import { money } from './goods.js'

const steel = 0xdfe5e7,
  tin = 0xacb8ba,
  brass = 0xe4b969,
  iron = 0x28262b,
  ivory = 0xffeed3,
  sides = [-1, 1]
const trim = new T.MeshStandardMaterial({
  vertexColors: true,
  metalness: 0.72,
  roughness: 0.24,
  side: T.DoubleSide,
})
const enamel = new T.MeshStandardMaterial({
  vertexColors: true,
  roughness: 0.57,
  metalness: 0.06,
  side: T.DoubleSide,
})
const glass = new T.MeshStandardMaterial({
  vertexColors: true,
  roughness: 0.095,
  metalness: 0.52,
  side: T.DoubleSide,
})
const light = new T.MeshBasicMaterial({
  vertexColors: true,
  side: T.DoubleSide,
})
const artwork = new Map()
let alloy

// One reusable tile per sheet. Recessed seams, narrow grain and offset
// rivet highlights stay legible at the counter without thousands of fasteners.
function skin() {
  if (!alloy) {
    const map = paint(512, 512, (c, w, h) => {
      const next = rand(704)
      c.fillStyle = '#f1f4f5'
      c.fillRect(0, 0, w, h)
      for (let j = 0; j < 4400; j++) {
        c.fillStyle = j % 2 ? '#28212608' : '#ffffff41'
        c.fillRect(
          next() * 800 - 300,
          next() * h,
          next() * 310,
          0.15 + next() * 0.82,
        )
      }
      c.fillStyle = '#56585f'
      c.fillRect(0, 0, 1.5, h)
      c.fillRect(0, 0, w, 1.5)
      c.fillStyle = '#fff'
      c.fillRect(2, 0, 2, h)
      c.fillRect(0, 2, w, 2)
      for (let i = 0; i < 16; i++) {
        const d = i * 32 + 9
        for (const [x, y] of [
          [9, d],
          [d, 9],
        ]) {
          c.fillStyle = '#656c76'
          c.beginPath()
          c.arc(x, y, 2.6, 0, tau)
          c.fill()
          c.fillStyle = '#ffffff'
          c.fillRect(x - 1.7, y - 2, 3.1, 2.5)
        }
      }
    })
    map.wrapS = map.wrapT = T.RepeatWrapping
    alloy = new T.MeshStandardMaterial({
      map,
      roughness: 0.225,
      metalness: 0.69,
      side: T.DoubleSide,
      vertexColors: true,
      bumpMap: map,
      bumpScale: 0.00032,
    })
  }
  return alloy
}

// Continuous pressed-metal shell. Each section bends smoothly through
// the four quarter-round end caps. Omit the hatch and tandem wheel wells
// from the index buffer, so both openings are physically clear.
function shell(group) {
  const positions = [],
    normals = [],
    uv = [],
    triangles = [],
    colors = []
  const edge = [],
    arc = 0.765,
    half = 3.3 - arc,
    end = 1.275 - arc
  for (const side of [1, -1]) {
    for (const x of [-half, -1.6, -0.87, 0.87, 1.6])
      edge.push([side * x, side * end, 0, side])
    for (const k of [0, 1])
      for (let j = 0; j <= 12; j++) {
        const t = ((k + j / 12) * Math.PI) / 2
        edge.push([
          side * half,
          side * (k ? -end : end),
          side * Math.sin(t),
          side * Math.cos(t),
        ])
      }
  }
  const profile = [
    [0.4, 0, 0x8f8880],
    [0.765, 0, 0xd2c8b6],
    [1.36, 0, 0xfbf2dc],
    [1.55, 0, 0xc5c4bb],
    [1.75, 0, 0xa3adb6],
    [2.11, 0, 0xc8d6de],
    [2.5, 0, 0xf8faf9],
  ]
  for (let i = 1; i <= 11; i++) {
    const theta = (i * Math.PI) / 22
    profile.push([2.5 + 0.635 * Math.sin(theta), theta, 0xf8faf9])
  }
  const n = edge.length
  let dist = 0
  for (let j = 0; j <= n; j++) {
    const [x, z, a, b] = edge[j % n]
    if (j > 0) {
      const [u, v, c, d] = edge[j - 1]
      dist += Math.hypot(x - u + arc * (a - c), z - v + arc * (b - d))
    }
    for (const [i, [y, t, col]] of profile.entries()) {
      const r = arc - 0.635 * (1 - Math.cos(t))
      const k = positions.length / 3
      positions.push(x + r * a, y, z + r * b)
      normals.push(a * Math.cos(t), Math.sin(t), b * Math.cos(t))
      colors.push(...new T.Color(col).toArray())
      uv.push(dist / 1.18, (y - 0.4 + 0.635 * (t - Math.sin(t))) / 0.96)
      if (!j || !i) continue
      const part = (j - 1) % (n / 2)
      if ((part === 2 && i === 1) || (j <= 4 && j >= 2 && i >= 3 && i <= 6))
        continue
      const prev = k - profile.length
      triangles.push(prev - 1, k - 1, k, prev - 1, k, prev)
    }
  }
  // The roof's central flat and the underside.
  const cap = (row, sign) => {
    for (let j = 1; j < n - 1; j++) {
      const b = row + profile.length * j,
        c = b + profile.length
      triangles.push(row, sign > 0 ? b : c, sign > 0 ? c : b)
    }
  }
  cap(profile.length - 1, 1)
  cap(0, -1)
  const geo = new T.BufferGeometry()
  for (const [key, data] of Object.entries({
    position: positions,
    normal: normals,
    color: colors,
    uv,
  }))
    geo.setAttribute(
      key,
      new T.Float32BufferAttribute(data, key === 'uv' ? 2 : 3),
    )
  geo.setIndex(triangles)
  const mesh = new T.Mesh(geo, skin())
  mesh.receiveShadow = mesh.castShadow = true
  group.add(mesh)
}

function runningGear({ m, metal, bulbs }) {
  for (const s of sides) {
    const z = s * 1.26
    m.box(0, 0.455, s * 0.95, 1.78, 0.61, 0.1, iron)
    metal.box(0, 0.77, z, 1.77, 0.046, 0.034, steel)
    for (const side of sides) {
      metal.box(0.87 * side, 0.582, z, 0.03, 0.364, 0.034, steel)
      m.box(side * 1.65, 0.415, s * 1.235, 1.57, 0.105, 0.071, iron)
      // Stabilizers with ground pads.
      m.box(side * 2.33, 0.018, s * 0.96, 0.25, 0.036, 0.155, iron)
      metal.pole(
        [side * 2.33, 0.024, s * 0.96],
        [side * 2.15, 0.4, s * 0.96],
        0.031,
        0.044,
        tin,
      )
      const p = side * 0.39
      const ring = (a, b, r, q, col, target = metal) =>
        target.pole([p, 0.356, s * a], [p, 0.356, s * b], r, q, col, 30)
      ring(1, 1.216, 0.356, 0.356, 0x17191d, m)
      ring(1.216, 1.246, 0.356, 0.323, 0x212124, m)
      ring(1.246, 1.254, 0.323, 0.235, 0x2b292c, m)
      ring(1.254, 1.255, 0.235, 0.209, ivory, m)
      ring(1.255, 1.245, 0.209, 0.178, iron, m)
      ring(1.245, 1.262, 0.178, 0.167, steel)
      ring(1.262, 1.256, 0.167, 0.117, tin)
      ring(1.256, 1.274, 0.117, 0.088, steel)
      ring(1.274, 1.274, 0.088, 0, steel)
      for (let i = 0; i < 8; i++) {
        const a = (i * tau) / 8
        m.box(
          p + 0.144 * Math.cos(a),
          0.356 + 0.144 * Math.sin(a),
          s * 1.261,
          0.03,
          0.03,
          0.006,
          iron,
        )
      }
      metal.box(side * 2.395, 0.715, z, 0.153, 0.07, 0.041, steel)
      bulbs.box(
        side * 2.395,
        0.715,
        s * 1.283,
        0.109,
        0.034,
        0.012,
        side === 1 ? 0xffb04c : 0xf55136,
      )
    }
  }
}

// Radius-corner wrap windows, chrome bead and rubber weather strip.
function windowPane({ m, metal, tint }, x, y, z, w, h, yaw) {
  const cs = Math.cos(yaw),
    sn = Math.sin(yaw)
  const at = (u, v, b) => [x + u * cs + b * sn, y + v, z - u * sn + b * cs]
  const r = Math.min(0.151, h * 0.38)
  function point(i, inset, d) {
    const k = Math.floor(i / 7) % 4
    const a = ((k + (i % 7) / 6) * Math.PI) / 2
    return at(
      (k === 0 || k === 3 ? 1 : -1) * (w / 2 - r) + (r - inset) * Math.cos(a),
      (k < 2 ? 1 : -1) * (h / 2 - r) + (r - inset) * Math.sin(a),
      d,
    )
  }
  for (let i = 0; i < 28; i++) {
    metal.quad(
      point(i, 0, 0),
      point(i + 1, 0, 0),
      point(i + 1, 0.023, 0.023),
      point(i, 0.023, 0.023),
      steel,
    )
    m.quad(
      point(i, 0.023, 0.023),
      point(i + 1, 0.023, 0.023),
      point(i + 1, 0.049, 0.014),
      point(i, 0.049, 0.014),
      iron,
    )
    tint.tri(
      point(i, 0.049, 0.014),
      point(i + 1, 0.049, 0.014),
      at(0, 0, 0.014),
      0x192a32,
    )
  }
}

function fittings(b, accent) {
  const { m, metal, bulbs } = b
  for (const side of sides) {
    // End windows and vented bumper trim.
    windowPane(b, 3.3 * side, 1.86, 0, 0.99, 0.654, (side * Math.PI) / 2)
    m.box(3.297 * side, 0.453, 0, 0.041, 0.089, 1.012, iron)
    for (const s of sides) {
      metal.box(3.302 * side, 0.795, 0.415 * s, 0.04, 0.16, 0.129, steel)
      bulbs.box(3.326 * side, 0.795, 0.415 * s, 0.019, 0.112, 0.094, 0xd4412d)
    }
    for (let j = -1; j <= 1; j++)
      bulbs.box(3.24 * side, 2.805, 0.194 * j, 0.034, 0.041, 0.068, 0xffb061)
  }
  for (const x of [-1.86, -0.68, 0.5])
    windowPane(b, x, 1.87, -1.275, 1.132, 0.834, Math.PI)
  m.box(1.924, 1.418, -1.281, 0.958, 2.021, 0.021, iron)
  metal.box(1.924, 1.418, -1.296, 0.919, 1.982, 0.019, tin)
  windowPane(b, 1.924, 1.885, -1.309, 0.711, 0.738, Math.PI)
  m.box(2.241, 1.238, -1.323, 0.158, 0.053, 0.047, iron)
  for (const z of [-1.28, 1.28])
    for (const [y, h, col] of [
      [1.127, 0.054, accent],
      [1.181, 0.012, brass],
    ]) {
      m.box(0, y, z, 5.06, h, 0.01, col)
    }
  windowPane(b, -2.089, 1.998, 1.275, 0.726, 0.446, 0)
  for (let j = 0; j < 7; j++)
    metal.box(-2.089, 1.411 + j * 0.036, 1.285, 0.54, 0.026, 0.03, tin)
  for (const x of [-1.46, 1.46]) {
    // Rooftop extractor with slatted return and rain cap.
    metal.box(x, 3.205, 0, 0.914, 0.164, 0.7, ivory)
    for (let j = 0; j < 11; j++)
      m.box(x + (j - 5) * 0.069, 3.206, 0.352, 0.039, 0.092, 0.018, iron)
    metal.box(x, 3.295, 0, 0.916, 0.027, 0.716, steel)
  }
}

function hatch({ m, metal, bulbs }, accent) {
  for (const s of sides) {
    metal.box(s * 1.608, 1.928, 1.249, 0.071, 1.194, 0.112, steel)
    m.box(s * 1.574, 1.927, 1.251, 0.018, 1.14, 0.087, iron)
    metal.pole(
      [s * 1.633, 1.678, 1.31],
      [s * 1.633, 2.452, 2.088],
      0.015,
      0.015,
      steel,
    )
    metal.pole(
      [s * 1.633, 1.678, 1.31],
      [s * 1.633, 2.103, 1.737],
      0.024,
      0.024,
      iron,
    )
  }
  metal.box(0, 2.51, 1.271, 3.31, 0.063, 0.087, steel)
  // Striped fabric above a row of warm filament bulbs.
  for (let i = -9; i <= 9; i++) {
    const x = i * 0.193
    m.quad(
      [x - 0.097, 2.512, 2.15],
      [x + 0.097, 2.512, 2.15],
      [x + 0.097, 2.817, 1.173],
      [x - 0.097, 2.817, 1.173],
      Math.abs(i) % 2 ? ivory : accent,
    )
    if (i % 2 === 0) {
      m.pole([x, 2.53, 2.069], [x, 2.474, 2.069], 0.022, 0.022, iron, 8)
      bulbs.pole(
        [x, 2.474, 2.069],
        [x, 2.444, 2.069],
        0.02,
        0.034,
        0xffd9a6,
        10,
      )
      bulbs.pole(
        [x, 2.444, 2.069],
        [x, 2.418, 2.069],
        0.034,
        0.005,
        0xfff4d5,
        10,
      )
    }
  }
  m.box(0, 2.661, 2.142, 3.666, 0.329, 0.074, accent)
  metal.box(0, 2.488, 2.142, 3.677, 0.017, 0.082, brass)
  // Counter with two folded gussets and a slim wood cutting surface.
  metal.box(0, 1.303, 1.16, 3.485, 0.046, 0.44, steel)
  for (let i = 0; i < 10; i++)
    m.box(
      0,
      1.343,
      0.967 + i * 0.043,
      3.485,
      0.035,
      0.042,
      i % 2 ? 0xbc8457 : 0xc88d5e,
    )
  for (const x of [-1.43, 1.43])
    metal.pole([x, 1.122, 1.277], [x, 1.285, 1.364], 0.014, 0.02, tin)
}

function kitchen({ m, metal, bulbs }, accent) {
  // Matte lining, inset cupboards, cream tiles and under-shelf task lighting.
  m.box(0, 1.562, -1.212, 4.91, 2.332, 0.047, 0xa5947f)
  metal.box(0, 1.272, -0.886, 4.91, 0.072, 0.613, steel)
  for (let i = 0; i < 16; i++) {
    const x = 0.304 * (i - 7.5)
    for (let j = 0; j < 5; j++)
      m.box(
        x,
        1.386 + 0.152 * j,
        -1.184,
        0.299,
        0.145,
        0.019,
        [0xf6ddaf, 0xe8ede5, 0xfff2dc][(7 * i + 2 * j) % 3],
      )
    m.box(x, 2.376, -1.016, 0.292, 0.573, 0.353, accent)
    metal.box(x, 2.146, -0.81, 0.132, 0.014, 0.042, brass)
  }
  metal.box(0, 2.072, -1, 4.89, 0.035, 0.44, tin)
  bulbs.box(0, 2.05, -0.81, 4.53, 0.017, 0.027, 0xffe6af)
  const round = (x, y, z, h, a, b, col, n = 10, batch = m) =>
    batch.pole([x, y, z], [x, y + h, z], a, b, col, n)
  for (let j = 0; j < 2; j++) {
    const y = 1.32 + j * 0.372
    metal.box(-1.397, y, -0.998, 1.885, 0.032, 0.354, steel)
    for (let i = 0; i < 11; i++) {
      const x = -2.221 + i * 0.164,
        z = -0.939
      round(
        x,
        y + 0.016,
        z,
        0.147,
        0.056,
        0.056,
        [0x497365, 0xb85230, 0xd18a38, 0x9a3732][(i + j * 2) % 4],
      )
      round(x, y + 0.163, z, 0.053, 0.056, 0.021, 0x695c38)
      round(x, y + 0.216, z, 0.043, 0.021, 0.021, brass)
      m.box(x, y + 0.094, z + 0.054, 0.076, 0.075, 0.007, ivory)
    }
  }
  // Prep range, hood, cooling rack and stack of takeout trays.
  metal.box(1.355, 1.39, -0.852, 1.61, 0.165, 0.521, tin)
  m.box(1.341, 1.487, -0.854, 1.607, 0.029, 0.508, iron)
  for (let i = 0; i < 5; i++)
    metal.pole(
      [0.714 + i * 0.302, 1.391, -0.586],
      [0.714 + i * 0.302, 1.391, -0.565],
      0.036,
      0.031,
      iron,
      12,
    )
  metal.box(1.355, 2.149, -0.74, 1.704, 0.222, 0.799, tin)
  m.box(1.355, 2.06, -0.335, 1.646, 0.021, 0.015, iron)
  for (let i = 0; i < 8; i++)
    round(0.055, 1.312 + i * 0.024, -0.975, 0.032, 0.117, 0.14, ivory, 18)
  for (let j = 0; j < 3; j++) {
    const x = 0.838 + j * 0.461
    round(x, 1.499, -0.833, 0.18, 0.163, 0.166, steel, 24, metal)
    round(x, 1.679, -0.833, 0.021, 0.173, 0.02, tin, 24, metal)
    round(x, 1.7, -0.833, 0.036, 0.028, 0.039, iron)
  }
  // Lidded cups, condiment bottles and a napkin dispenser at pickup.
  for (let j = 0; j < 2; j++) {
    const x = -1.404 + j * 0.173
    const y = 1.361,
      z = 1.114
    round(x, y, z, 0.23, 0.046, 0.068, ivory, 18)
    round(x, y + 0.044, z, 0.099, 0.054, 0.063, accent, 18)
    for (let i = 0; i < 4 + 3 * j; i++)
      round(x, y + 0.207 + i * 0.014, z, 0.008, 0.071, 0.07, ivory, 18)
    round(x, y + 0.262 + j * 0.042, z, 0.002, 0.068, 0, 0xa88c73, 18)
  }
  for (let j = 0; j < 3; j++) {
    const x = 1.476 - j * 0.12
    const color = [0xbc321c, 0xe8ab36, 0xe6ddbd][j]
    round(x, 1.361, 1.188, 0.173, 0.048, 0.047, color)
    round(x, 1.534, 1.188, 0.04, 0.047, 0.031, color)
    round(x, 1.574, 1.188, 0.017, 0.033, 0.033, ivory)
    round(x, 1.591, 1.188, 0.046, 0.019, 0.004, color)
  }
  metal.box(0.98, 1.459, 1.16, 0.236, 0.197, 0.163, steel)
  m.box(0.98, 1.499, 1.244, 0.173, 0.021, 0.008, iron)
  m.box(0.98, 1.494, 1.262, 0.119, 0.026, 0.034, ivory)
  // Crinkle-cut fries and split toasted rolls in paper boats.
  const rng = rand(47)
  for (const x of [-0.72, 0.63]) {
    const z = 1.206
    m.box(x, 1.375, z, 0.288, 0.026, 0.157, ivory)
    for (const side of sides)
      m.box(
        x,
        1.399,
        z + 0.08 * side,
        0.307,
        0.047,
        0.009,
        side > 0 ? accent : ivory,
      )
    for (let i = 0; i < 24; i++) {
      const a = x + 0.098 + 0.076 * (rng() - 0.5),
        d = z + 0.12 * (rng() - 0.5)
      m.pole(
        [a, 1.378, d],
        [
          a + 0.044 * (rng() - 0.21),
          1.433 + 0.102 * rng(),
          d + 0.03 * (rng() - 0.5),
        ],
        0.009,
        0.007,
        i % 2 ? 0xf7bb4e : 0xe49c32,
        4,
      )
    }
    const u = x - 0.052
    round(u, 1.388, z, 0.031, 0.062, 0.077, 0xb9652a, 18)
    round(u, 1.419, z, 0.018, 0.08, 0.08, 0x612812, 18)
    m.box(u, 1.439, z, 0.125, 0.008, 0.127, 0xf4a134, 0.28)
    round(u, 1.445, z, 0.017, 0.082, 0.074, 0x769846, 12)
    round(u, 1.462, z, 0.028, 0.075, 0.07, 0xb55d25, 18)
    round(u, 1.49, z, 0.011, 0.071, 0.054, 0xde9036, 18)
    round(u, 1.501, z, 0.006, 0.054, 0, 0xf2b556, 18)
    for (let i = 0; i < 15; i++)
      m.box(
        u + 0.067 * (rng() - 0.5),
        1.506,
        z + 0.069 * (rng() - 0.5),
        0.005,
        0.002,
        0.003,
        ivory,
        rng() * tau,
      )
  }
}

function graphics(group, { m, metal }, spec) {
  const { accent, name, subtitle, menu } = spec
  const key = JSON.stringify([
    name,
    subtitle,
    accent,
    menu.map((r) => [r.name, r.price]),
  ])
  if (!artwork.has(key)) {
    const color = new T.Color(accent).lerp(new T.Color(0x132b32), 0.31)
    const bg = '#' + color.getHexString()
    const gold = '#ffcd80',
      paper = '#fff5d8'
    const card = (w, h, draw) => {
      const map = paint(w, h, (c) => {
        c.fillStyle = bg
        c.fillRect(0, 0, w, h)
        c.strokeStyle = gold
        c.lineWidth = 2
        c.strokeRect(6, 6, w - 12, h - 12)
        c.textAlign = 'center'
        draw(c, w, h)
      })
      return new T.MeshBasicMaterial({ map })
    }
    const banner = card(1536, 132, (c, w, h) => {
      c.font = 'italic bold 102px Georgia,serif'
      c.fillStyle = '#15212d'
      c.fillText(name, w / 2 + 3, 104, w * 0.71)
      c.fillStyle = paper
      c.fillText(name, w / 2, 101, w * 0.71)
      for (const s of sides) {
        c.save()
        c.translate(w / 2 + s * 628, h * 0.5)
        c.rotate(s * 0.025)
        c.fillStyle = gold
        c.beginPath()
        c.arc(0, -4, 29, Math.PI, tau)
        c.fill()
        for (let j = 0; j < 4; j++) {
          c.beginPath()
          for (let k = -71 + j * 8; k <= 71 - j * 8; k++)
            c.lineTo(k, 3 + j * 9 + 3.1 * Math.cos(k * 0.144))
          c.stroke()
        }
        c.restore()
      }
    })
    const strap = card(960, 120, (c, w) => {
      c.fillStyle = paper
      c.font = 'bold 56px Arial,sans-serif'
      c.fillText(subtitle.toUpperCase(), w * 0.5, 80, w * 0.89)
    })
    const chalkboard = card(512, 672, (c, w, h) => {
      c.fillStyle = paper
      c.font = 'italic bold 55px Georgia,serif'
      c.fillText(name, w * 0.5, 86, w * 0.84)
      c.fillStyle = gold
      c.fillRect(40, 118, w - 80, 3)
      const gap = (h - 170) / Math.max(1, menu.length)
      for (const [i, row] of menu.entries()) {
        const y = 150 + (i + 0.5) * gap + 10
        c.fillStyle = paper
        c.font = 'bold 31px Arial,sans-serif'
        c.textAlign = 'left'
        c.fillText(row.name, 32, y, 311)
        c.textAlign = 'right'
        c.fillStyle = gold
        c.fillText(money(row.price), w - 32, y, 113)
      }
    })
    artwork.set(key, { banner, strap, chalkboard })
  }
  const { banner, strap, chalkboard } = artwork.get(key)
  plane(group, banner, 0, 2.661, 2.181, 3.644, 0.313)
  m.box(0, 1.036, 1.29, 2.8, 0.356, 0.033, accent)
  plane(group, strap, 0, 1.036, 1.309, 2.78, 0.348)
  plane(group, strap, 0, 1.036, -1.294, 2.78, 0.348, Math.PI)
  metal.box(2.094, 1.797, 1.303, 0.84, 1.091, 0.049, brass)
  plane(group, chalkboard, 2.094, 1.797, 1.33, 0.802, 1.053)
}

export function plazaTrailer(group, spec) {
  const b = {
    m: new Batch(),
    metal: new Batch(),
    bulbs: new Batch(),
    tint: new Batch(),
  }
  shell(group)
  runningGear(b)
  fittings(b, spec.accent)
  hatch(b, spec.accent)
  kitchen(b, spec.accent)
  graphics(group, b, spec)
  b.m.mesh(group, enamel)
  b.metal.mesh(group, trim)
  b.bulbs.mesh(group, light, false)
  b.tint.mesh(group, glass, false)
}
