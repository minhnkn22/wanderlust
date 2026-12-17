// The two tower offsets and the direction of the long wall are in the
// collision plan. All ornament is fitted in the museum frame in metres.
import * as T from 'three'
import { Batch, paint, plane, rand, tau } from './geometry.js'
import { panes } from './glazing.js'
import { worldAt } from './boarding.js'
import { surfaces } from './surfaces.js'
import { lanternEye } from './lanternEye.js'
import { pennant } from './pierKit.js'
import { terrainFor } from './cliffGrade.js'
import { lightPlan, pointWalks } from './cliffFootprint.js'
import { paving } from './world.js'
import { StreetSurface, sidewalk } from './townPaving.js'

const { tower, hall, mast } = lightPlan
const cream = 0xebe7d8,
  ivory = 0xfff6df,
  gray = 0xa7a999,
  shadow = 0x514340,
  green = 0x1b3d37,
  slate = 0x34363a,
  bronze = 0xac8542
const sides = [-1, 1]
const materials = new Map()
function cached(key, build) {
  if (!materials.has(key)) materials.set(key, build())
  return materials.get(key)
}

// Rain-white mortar and salt stains across the edges of individual courses.
// A repeat covers 16 stretchers by 48 courses. Physical scale 3.84 m.
function bond() {
  const random = rand(1885)
  const map = paint(768, 768, (c, w, h) => {
    c.fillStyle = '#b09480'
    c.fillRect(0, 0, w, h)
    for (let j = 0; j < 48; j++)
      for (let i = -1; i < 16; i++) {
        const x = i * 48 + (j % 2) * 24,
          y = j * 16,
          v = Math.floor(random() * 39)
        c.fillStyle =
          'rgb(' +
          (124 + v) +
          ',' +
          (53 + v * 0.77) +
          ',' +
          (37 + v * 0.78) +
          ')'
        c.fillRect(x + 0.7, y + 0.7, 46.9, 14.5)
        c.fillStyle = '#44161a65'
        c.fillRect(x + 0.7, y + 0.6, 46.9, 1.7)
        c.fillStyle = '#fff6d735'
        c.fillRect(x + 1.1, y + 14, 46.8, 1.6)
        for (let k = 0; k < 7; k++) {
          c.fillStyle = k % 2 ? '#fff7e339' : '#240f0e38'
          c.fillRect(
            x + random() * 45,
            y + random() * 14,
            random() * 6,
            random() * 2.1,
          )
        }
        if (random() < 0.22)
          for (let k = 0; k < 13; k++) {
            c.fillStyle = '#eee1cb47'
            c.fillRect(
              x + random() * 21,
              y + random() * 14,
              random() * 13,
              random() * 5,
            )
          }
      }
    // Broken lime edges and blooms in damp seams, kept in the albedo atlas.
    for (let i = 0; i < 4700; i++) {
      const x = random() * w,
        y = Math.round(random() * 48) * 16
      c.fillStyle = i % 7 ? '#ebdbbf68' : '#ead9c78c'
      c.fillRect(x, y - random() * 3.1, random() * 9, random() * 4.7)
    }
    const im = c.getImageData(0, 0, w, h)
    for (let i = 0; i < im.data.length; i += 4) {
      const grain = (random() - 0.5) * 47
      for (let j = 0; j < 3; j++) im.data[i + j] += grain
    }
    c.putImageData(im, 0, 0)
  })
  map.wrapS = map.wrapT = T.RepeatWrapping
  // Inverted relief, as the lime joints are brighter than the bricks.
  return new T.MeshStandardMaterial({
    map,
    bumpMap: map,
    bumpScale: -0.012,
    roughness: 0.92,
    side: T.DoubleSide,
    vertexColors: true,
  })
}

function building(group, m, low) {
  const bricks = new Batch(),
    faceUV = []
  function wall(a, b, c, d, tint = 0xffffff) {
    const axis = Math.abs(a[0] - b[0]) > Math.abs(a[2] - b[2]) ? 0 : 2
    bricks.quad(a, b, c, d, tint)
    for (const p of [a, b, c, a, c, d]) faceUV.push(p[axis] / 3.84, p[1] / 3.84)
  }
  function shell({ x, z, w, d }, y, t, k = 0, fade = 0xffffff) {
    for (const s of sides) {
      const point = (u, v, h, f = 0) => [
        x + u * (w / 2 - f),
        h,
        z + v * (d / 2 - f),
      ]
      wall(
        point(s, -s, y),
        point(s, s, y),
        point(s, s, t, k),
        point(s, -s, t, k),
        fade,
      )
      wall(
        point(s, s, y),
        point(-s, s, y),
        point(-s, s, t, k),
        point(s, s, t, k),
        fade,
      )
    }
  }
  shell(hall, -0.4, 3.23)
  shell(tower, -0.1, 7.72, 0.65)
  shell(
    { ...tower, w: tower.w + 0.05, d: tower.d + 0.05 },
    -0.35,
    0.28,
    0,
    0xc8b3a4,
  )
  // Shingled gable with a return under the rakes.
  const { x, z, w, d } = hall,
    e = w / 2,
    a = d / 2
  for (const s of sides) {
    const sideZ = z + s * a
    wall(
      [x - e, 3.23, sideZ],
      [x + e, 3.23, sideZ],
      [x, 4.67, sideZ],
      [x, 4.67, sideZ],
    )
    const run = e + 0.42
    const pt = (u, b, y = 0) => [
      x + run * s * u,
      4.73 - 1.47 * u + y,
      z + b * (a + 0.33),
    ]
    m.quad(pt(0, -1), pt(0, 1), pt(1, 1), pt(1, -1), slate)
    for (const t of sides) {
      m.pole(pt(0, t, -0.08), pt(1, t, -0.08), 0.103, 0.103, cream, 6)
    }
    const toss = rand(1967)
    if (!low) {
      for (let j = 0; j < 20; j++) {
        for (let k = 0; k < 32; k++) {
          const u = j / 20,
            v = (j + 1) / 20
          const p = Math.max(-1, -1 + (k - (j % 2) * 0.5) / 15.5),
            q = Math.min(1, p + 1 / 15.5 - 0.001)
          if (p > q) continue
          const c = new T.Color(0x494448).multiplyScalar(0.7 + toss() * 0.65)
          m.quad(
            pt(u, p, 0.006),
            pt(u, q, 0.006),
            pt(v, q, 0.029),
            pt(v, p, 0.029),
            c,
          )
        }
      }
    }
    for (const [offset, height, width, depth, color] of [
      [0.08, 2.956, 0.16, 0.11, gray],
      [0.12, 3.056, 0.25, 0.105, cream],
      [0.2, 3.16, 0.335, 0.14, ivory],
      [0.245, 3.256, 0.39, 0.077, green],
    ])
      m.box(
        x + s * (e + offset),
        height,
        z,
        width,
        depth,
        d + offset * 2,
        color,
      )
    if (!low)
      for (let k = 0; k < 65; k++)
        m.box(
          x + s * (e + 0.078),
          2.914,
          z + 0.137 * (k - 32),
          0.155,
          0.134,
          0.1,
          cream,
        )
  }
  m.pole([x, 4.735, z - a], [x, 4.735, z + a + 0.36], 0.084, 0.084, slate, 7)
  const skin = bricks.mesh(group, cached('brick', bond))
  skin.geometry.setAttribute('uv', new T.Float32BufferAttribute(faceUV, 2))
  const { x: cx, z: cz, w: tw } = tower
  // Deep-set louvered slots project onto the sloping seaward wall.
  for (const y of [2.46, 6.22]) {
    const f = (u, h, v) => [cx + u, h, cz - tw * 0.5 + (h * 0.65) / 7.72 - v]
    function strip(a, b, t, v, d, c) {
      m.quad(f(a, t, d), f(b, t, d), f(b, v, d), f(a, v, d), c)
    }
    strip(-0.237, 0.237, y - 0.494, y + 0.51, 0.01, gray)
    strip(-0.206, 0.206, y - 0.452, y + 0.48, 0.023, 0x172427)
    for (let i = -5; i < 6; i++)
      strip(-0.18, 0.18, y + i * 0.078, y + i * 0.078 + 0.012, 0.029, 0x646f67)
    strip(-0.018, 0.018, y - 0.445, y + 0.46, 0.031, slate)
    m.box(
      cx,
      y - 0.49,
      cz - tw * 0.5 + ((y - 0.49) * 0.65) / 7.72 - 0.025,
      0.54,
      0.068,
      0.117,
      cream,
    )
  }
}
function front(g, m, low) {
  const { x, z, w } = hall
  const door = x + w * 0.5,
    glass = new Batch()
  for (const s of sides) {
    const frame = (u, h, d, b, v, a, c) =>
      m.box(x + s * (w * 0.5 + d), h, z - u, a, v, b, c)
    // Bars cast short shadows on the two sash windows.
    for (const side of sides) {
      const q = side * 2.36
      frame(q, 1.61, 0.025, 1.05, 1.84, 0.054, shadow)
      frame(q, 1.61, 0.054, 0.925, 1.76, 0.058, cream)
      const pane = (u, h) => [x + s * (w * 0.5 + 0.099), h, z - q - u]
      glass.quad(
        pane(-0.404, 0.79),
        pane(0.404, 0.79),
        pane(0.404, 2.43),
        pane(-0.404, 2.43),
        0xffffff,
      )
      frame(q, 1.6, 0.119, 0.884, 0.053, 0.051, ivory)
      frame(q, 0.69, 0.102, 1.108, 0.103, 0.233, cream)
      for (const t of sides) {
        frame(q + t * 0.295, 1.616, 0.117, 0.027, 1.625, 0.031, gray)
        if (s > 0) {
          frame(q + t * 0.695, 1.604, 0.051, 0.3, 1.82, 0.097, green)
          for (const y of [0.9, 1.609, 2.3])
            frame(
              q + t * 0.695,
              y,
              0.104,
              0.172,
              y === 1.609 ? 0.981 : 0.21,
              0.024,
              gray,
            )
        }
      }
      for (const i of [-1, 0, 1])
        frame(q + i * 0.27, 1.61, 0.106, 0.027, 1.65, 0.026, cream)
      if (!low) {
        for (let j = -3; j <= 3; j++)
          frame(q + 0.101 * j, 1.61, 0.143, 0.021, 1.669, 0.025, slate)
        for (const t of sides)
          frame(q, 1.61 + t * 0.56, 0.143, 0.925, 0.032, 0.047, slate)
        for (let j = -6; j <= 6; j++) {
          const u = j * 0.081
          frame(
            q + u,
            2.627 - u * u * 0.309,
            0.046,
            0.071,
            0.237,
            0.094,
            j % 3 ? 0x924730 : 0xa15c43,
          )
        }
      }
    }
    if (s < 0) continue
    frame(0, 1.2, 0.079, 1.34, 2.42, 0.17, shadow)
    frame(0, 1.18, 0.13, 1.215, 2.267, 0.111, green)
    frame(0, 0.073, 0.215, 1.54, 0.13, 0.412, 0x514d41)
    for (const t of sides) {
      for (const j of [-1, 0, 1])
        frame(
          t * 0.717 + j * 0.061,
          1.263,
          0.109,
          0.05,
          2.32,
          0.211,
          j === 0 ? gray : cream,
        )
      frame(t * 0.717, 2.383, 0.114, 0.27, 0.144, 0.245, cream)
      frame(t * 0.717, 0.135, 0.114, 0.23, 0.271, 0.228, cream)
      for (let i = 0; i < 4; i++) {
        frame(
          t * 0.277,
          0.395 + i * 0.539,
          0.187,
          0.452,
          0.448,
          0.023,
          0x0f2721,
        )
        frame(t * 0.277, 0.393 + i * 0.539, 0.195, 0.39, 0.376, 0.045, 0x22463a)
      }
      frame(t * 1.073, 1.735, 0.039, 0.371, 0.247, 0.086, bronze)
      frame(t * 1.073, 1.735, 0.087, 0.346, 0.224, 0.023, green)
      for (let j = -2; j <= 2; j++)
        frame(
          t * 1.073,
          1.735 + j * 0.025,
          0.101,
          0.216 - Math.abs(j) * 0.027,
          0.009,
          0.012,
          0xb99a63,
        )
    }
    frame(0.49, 1.168, 0.221, 0.071, 0.291, 0.058, bronze)
    frame(0.49, 1.209, 0.297, 0.046, 0.197, 0.059, bronze)
    frame(0, 2.55, 0.102, 1.84, 0.208, 0.247, ivory)
    m.tri(
      [door + 0.152, 2.65, z - 0.91],
      [door + 0.152, 2.65, z + 0.91],
      [door + 0.152, 2.98, z],
      green,
    )
    for (const t of sides)
      m.pole(
        [door + 0.178, 2.634, z + 0.934 * t],
        [door + 0.178, 2.975, z],
        0.052,
        0.052,
        cream,
        6,
      )
    const sign = cached(
      'sign',
      () =>
        new T.MeshLambertMaterial({
          map: paint(768, 80, (c, width, h) => {
            c.fillStyle = '#fff6df'
            c.fillRect(0, 0, width, h)
            c.fillStyle = '#192825'
            c.textAlign = 'center'
            c.font = 'bold 59px Georgia,serif'
            c.fillText('Santa Cruz Surfing Museum', width / 2, 59, 728)
          }),
        }),
    )
    plane(
      g,
      sign,
      door + 0.232,
      2.55,
      z,
      1.822,
      0.191,
      Math.PI / 2,
    ).receiveShadow = true
  }
  glass.mesh(g, panes, false)
}

function gallery(g, m, low) {
  const { x, z } = tower
  for (const [h, w, d, c] of [
    [7.65, 3.44, 0.12, gray],
    [7.76, 3.72, 0.105, cream],
    [7.86, 3.96, 0.123, ivory],
    [7.94, 4, 0.062, green],
  ])
    m.box(x, h, z, w, d, w, c)
  for (let i = 0; i < 4; i++) {
    const p = (u, h) => [
      x + u * Math.cos((i * tau) / 4) + 1.89 * Math.sin((i * tau) / 4),
      h,
      z - u * Math.sin((i * tau) / 4) + 1.89 * Math.cos((i * tau) / 4),
    ]
    m.pole(p(-1.89, 7.94), p(-1.89, 8.924), 0.033, 0.026, cream, 5)
    for (const h of [8.37, 8.91])
      m.pole(p(-1.89, h), p(1.89, h), 0.021, 0.022, cream, 5)
  }
  const panes = new Batch()
  const oct = (p, h, r) => [
    x + r * Math.cos(((p + 0.5) * tau) / 8),
    h,
    z + r * Math.sin(((p + 0.5) * tau) / 8),
  ]
  for (let i = 0; i < 8; i++) {
    const band = (h, y, r, u, c, b = m) =>
      b.quad(oct(i, h, r), oct(i, y, u), oct(i + 1, y, u), oct(i + 1, h, r), c)
    band(7.95, 8.54, 1.335, 1.335, cream)
    band(8.54, 8.68, 1.335, 1.404, gray)
    band(8.68, 8.81, 1.404, 1.374, ivory)
    band(8.81, 9.9, 1.28, 1.28, 0xc5eafa, panes)
    m.pole(oct(i, 8.81, 1.28), oct(i, 9.91, 1.28), 0.047, 0.042, cream, 5)
    band(9.89, 10.025, 1.352, 1.447, ivory)
    band(10.025, 10.102, 1.447, 1.427, slate)
    band(10.102, 11.21, 1.427, 0.2, i % 3 ? 0x54514d : 0x474847)
    m.pole(oct(i, 10.074, 1.429), oct(i, 11.24, 0.2), 0.032, 0.026, slate, 5)
    m.tri(oct(i, 8.8, 1.38), [x, 8.8, z], oct(i + 1, 8.8, 1.38), gray)
    m.tri(oct(i, 9.95, 1.41), [x, 9.95, z], oct(i + 1, 9.95, 1.41), 0x444036)
  }
  const window = cached(
    'glass',
    () =>
      new T.MeshStandardMaterial({
        color: 0x8ebdce,
        vertexColors: true,
        transparent: true,
        opacity: 0.325,
        depthWrite: false,
        roughness: 0.18,
      }),
  )
  panes.mesh(g, window, false)
  const shaft = (y, t, r, u, c) =>
    m.pole([x, y, z], [x, t, z], r, u, c, low ? 8 : 16)
  shaft(11.2, 11.31, 0.236, 0.145, cream)
  shaft(11.31, 11.5, 0.145, 0.211, cream)
  shaft(11.5, 11.69, 0.211, 0.11, cream)
  shaft(11.69, 11.98, 0.105, 0.004, slate)
  shaft(8.78, 9.13, 0.168, 0.142, slate)
  shaft(9.11, 9.165, 0.235, 0.222, cream)
  shaft(9.49, 9.58, 0.188, 0.068, cream)
  return lanternEye(g, x, 9.418, z, (time) =>
    Math.exp(-Math.pow(Math.sin((time * Math.PI) / 5) * 7.4, 2)),
  )
}

// A separate, original bronze on a salt-grey plinth. Local +Z looks seaward.
// Vertical sections in metres keep both the board rocker and the cast relief
// inexpensive enough to see from the other end of the bluff.
function surfer(root, site, low, floor) {
  const [x, z] = site.points.statue
  const group = new T.Group()
  group.name = 'Surfer overlook'
  group.position.set(x, floor(x, z), z)
  group.rotation.y = 0.98
  root.add(group)
  const base = new Batch(),
    form = new Batch(),
    n = low ? 8 : 14
  const rise = 1.42
  const round = (h, t, r, u, color) =>
    base.pole([0, h, 0], [0, t, 0], r, u, color, 12)
  round(-0.45, 0.12, lightPlan.pedestal, 0.96, 0x90867a)
  round(0.12, 0.23, 0.96, 0.84, 0xc7b497)
  round(0.23, 0.28, 0.84, 0.8, 0x806f62)
  round(0.28, 1.21, 0.8, 0.636, 0x9c9487)
  round(1.21, 1.25, 0.636, 0.712, 0x6a6154)
  round(1.25, 1.36, 0.712, 0.712, 0xdebfa0)
  round(1.36, rise, 0.712, 0.647, 0x827562)
  for (let i = 0; i < 12; i++) {
    const at = (a) => [
      Math.cos((a * tau) / 12) * 0.647,
      rise,
      Math.sin((a * tau) / 12) * 0.647,
    ]
    base.tri(at(i), [0, rise, 0], at(i + 1), 0x5e5e4d)
  }
  // Small cast bronze dedication plate on the road side of the plinth.
  base.box(0, 0.803, -0.731, 0.51, 0.32, 0.053, 0x605442)
  base.box(0, 0.805, -0.763, 0.47, 0.273, 0.03, 0x263c37)
  for (let i = -2; i <= 2; i++)
    base.box(
      0,
      0.806 + i * 0.033,
      -0.78,
      0.348 - 0.024 * Math.abs(i),
      0.011,
      0.009,
      bronze,
    )
  base.mesh(group)
  const patina = 0x52675c,
    skin = 0x806347,
    burnish = 0x9d8257,
    dark = 0x473e2f
  // Each section is [height, center x, center z, radius x, radius z].
  function casting(tone, rows, count = n) {
    const pt = ([h, u, v, w, d], i) => [
      u + w * Math.sin((i * tau) / count),
      rise + h,
      v + d * Math.cos((i * tau) / count),
    ]
    for (let j = 1; j < rows.length; j++) {
      const a = rows[j - 1],
        b = rows[j]
      for (let i = 0; i < count; i++)
        form.quad(pt(a, i), pt(a, i + 1), pt(b, i + 1), pt(b, i), tone)
    }
  }
  casting(patina, [
    [0, 0.56, 0, 0.116, 0.035],
    [0.19, 0.576, -0.03, 0.205, 0.047],
    [0.62, 0.612, -0.059, 0.256, 0.052],
    [1.36, 0.66, -0.09, 0.31, 0.06],
    [2.17, 0.705, -0.058, 0.296, 0.054],
    [2.66, 0.733, -0.01, 0.25, 0.044],
    [2.96, 0.758, 0.06, 0.16, 0.036],
    [3.055, 0.764, 0.083, 0.079, 0.02],
    [3.085, 0.77, 0.091, 0.003, 0.001],
  ])
  for (const s of sides) {
    const ankle = -0.166 + s * 0.223,
      knee = -0.19 + s * 0.159,
      hip = -0.19 + s * 0.119
    casting(
      skin,
      [
        [0, ankle, 0.08 + s * 0.124, 0.086, 0.16],
        [0.062, ankle, 0.08 + s * 0.124, 0.089, 0.17],
        [0.136, ankle, 0.013 + s * 0.124, 0.057, 0.074],
        [0.346, ankle, 0.006 + s * 0.092, 0.085, 0.092],
        [0.48, knee, 0.016 + s * 0.078, 0.076, 0.09],
        [0.581, knee, 0.048 + s * 0.062, 0.077, 0.087],
        [0.78, hip, 0.012, 0.123, 0.136],
      ],
      low ? 6 : 10,
    )
    casting(patina, [
      [0.701, hip, 0.015, 0.131, 0.148],
      [0.954, hip, 0.008, 0.114, 0.155],
      [1.046, hip, 0.008, 0.128, 0.169],
      [1.117, hip, 0.008, 0.108, 0.139],
    ])
  }
  casting(skin, [
    [1.056, -0.19, 0.007, 0.216, 0.139],
    [1.18, -0.187, 0.012, 0.197, 0.14],
    [1.35, -0.173, -0.005, 0.214, 0.149],
    [1.56, -0.16, 0.012, 0.27, 0.154],
    [1.66, -0.161, 0.018, 0.273, 0.163],
    [1.754, -0.154, -0.004, 0.241, 0.129],
    [1.8, -0.145, 0.021, 0.116, 0.11],
    [1.906, -0.14, 0.021, 0.085, 0.077],
  ])
  casting(skin, [
    [1.836, -0.14, 0.076, 0.061, 0.095],
    [1.887, -0.14, 0.066, 0.099, 0.123],
    [1.98, -0.14, 0.042, 0.115, 0.136],
    [2.096, -0.14, 0.042, 0.124, 0.138],
    [2.172, -0.14, 0.041, 0.062, 0.089],
  ])
  casting(dark, [
    [1.877, -0.14, -0.047, 0.086, 0.067],
    [1.991, -0.14, -0.035, 0.135, 0.093],
    [2.092, -0.119, 0.032, 0.15, 0.165],
    [2.18, -0.124, 0.035, 0.119, 0.128],
    [2.224, -0.16, 0.03, 0.001, 0.001],
  ])
  const limb = (a, b, r, u, c = skin) =>
    form.pole(
      [a[0], a[1] + rise, a[2]],
      [b[0], b[1] + rise, b[2]],
      r,
      u,
      c,
      low ? 6 : 10,
    )
  // Rounded deltoids, ears, brows and strands break up the low sun.
  for (const s of sides) {
    const shoulder = -0.154 + s * 0.223
    casting(
      skin,
      [
        [1.59, shoulder, 0.004, 0.103, 0.11],
        [1.671, shoulder, 0.01, 0.13, 0.135],
        [1.738, shoulder, 0.01, 0.115, 0.106],
        [1.78, shoulder, 0.01, 0.042, 0.042],
        [1.791, shoulder, 0.01, 0.001, 0.001],
      ],
      8,
    )
    limb(
      [-0.14 + s * 0.116, 2.027, 0.04],
      [-0.14 + s * 0.114, 1.97, 0.046],
      0.027,
      0.021,
    )
    if (!low) {
      limb(
        [-0.14 + s * 0.018, 2.031, 0.173],
        [-0.14 + s * 0.083, 2.035, 0.148],
        0.012,
        0.011,
        dark,
      )
      limb(
        [-0.14 + s * 0.018, 2.046, 0.173],
        [-0.14 + s * 0.083, 2.051, 0.148],
        0.014,
        0.009,
        burnish,
      )
      limb(
        [-0.14, 1.926, 0.191],
        [-0.14 + s * 0.036, 1.926, 0.18],
        0.009,
        0.005,
        dark,
      )
      for (let j = 0; j < 7; j++) {
        const dx = (j - 3) * 0.036
        limb(
          [-0.139 + dx, 2.195, 0.055],
          [-0.128 + dx, 2.057 + s * 0.012, 0.165 - 2 * dx * dx],
          0.024,
          0.015,
          j % 2 ? dark : 0x58432f,
        )
      }
    }
  }
  limb([-0.14, 2.034, 0.16], [-0.143, 1.961, 0.187], 0.013, 0.028, burnish)
  limb([-0.374, 1.692, 0.003], [-0.552, 1.364, -0.077], 0.119, 0.069)
  limb([-0.552, 1.364, -0.077], [-0.52, 1.145, 0.041], 0.079, 0.059)
  limb([-0.52, 1.145, 0.041], [-0.39, 1.04, 0.086], 0.059, 0.055)
  limb([0.052, 1.678, 0.012], [0.19, 1.351, 0.042], 0.112, 0.07)
  limb([0.19, 1.351, 0.042], [0.389, 1.394, 0.018], 0.078, 0.049)
  limb([0.389, 1.394, 0.018], [0.498, 1.421, 0.008], 0.066, 0.056, burnish)
  for (let i = -1; i < 3; i++)
    limb(
      [0.454, 1.399 + i * 0.029, 0.001],
      [0.518, 1.399 + i * 0.029, -0.011],
      0.017,
      0.012,
      burnish,
    )
  form.mesh(
    group,
    cached(
      'patina',
      () =>
        new T.MeshStandardMaterial({
          vertexColors: true,
          roughness: 0.48,
          metalness: 0.42,
          side: T.DoubleSide,
        }),
    ),
  )
}

function promenade(root, site, level, low) {
  const [cx, cz] = site.points.light
  const path = new StreetSurface()
  for (let j = 0; j < pointWalks.length; j++) {
    const anchors = pointWalks[j],
      nodes = []
    let l = 0
    for (let k = 1; k < anchors.length; k++) {
      const [x, z] = anchors[k - 1],
        [u, v] = anchors[k]
      const length = Math.hypot(x - u, z - v)
      const n = Math.ceil(length / (low ? 2.25 : 1.15))
      for (let i = k === 1 ? 0 : 1; i <= n; i++)
        nodes.push({
          x: cx + x + ((u - x) * i) / n,
          z: cz + z + ((v - z) * i) / n,
          d: l + (i * length) / n,
        })
      l += length
    }
    const w = j === 3 ? 0.94 : 1.16
    let last
    for (const [i, q] of nodes.entries()) {
      const a = nodes[Math.max(0, i - 1)],
        b = nodes[Math.min(nodes.length - 1, i + 1)]
      const turn = Math.atan2(b.z - a.z, b.x - a.x)
      const width =
        w / Math.max(0.8, Math.cos(Math.atan2(b.z - q.z, b.x - q.x) - turn))
      function p(u) {
        const x = q.x - Math.sin(turn) * u,
          z = q.z + Math.cos(turn) * u
        const r = site.roadAt(x, z),
          grade = level(x, z)
        const ramp = T.MathUtils.smoothstep(10.66 - r.dist, 0, 1.85)
        return [
          x,
          grade + (site.ground(x, z) + 0.08 - grade) * ramp + 0.013 + j * 0.004,
          z,
        ]
      }
      const edges = [p(-width), p(width)]
      if (last) {
        path.patch(a.d, q.d, -w, w, w * 2, 0)
        path.quad(last[0], edges[0], edges[1], last[1], 0xf2e9da)
        for (const k of [0, 1]) {
          const end = edges[k],
            start = last[k]
          path.quad(
            start,
            end,
            [end[0], end[1] - 0.12, end[2]],
            [start[0], start[1] - 0.12, start[2]],
            0xa38873,
          )
        }
      }
      last = edges
    }
  }
  paving(path, root, sidewalk).name = 'Point paths'
}

export function cliffLight(root, site, low) {
  const floor = terrainFor(site)
  if (site.points.statue) surfer(root, site, low, floor)
  const { light } = site.points
  if (!light) return
  const [x, z] = light
  const m = new Batch()
  const g = new T.Group()
  g.name = 'Surfing Museum'
  g.position.set(x, floor(x, z), z)
  promenade(root, site, floor, low)
  g.rotation.y = lightPlan.angle
  root.add(g)
  building(g, m, low)
  front(g, m, low)
  const update = gallery(g, m, low)
  const { x: u, z: v } = mast
  m.pole([u, -0.4, v], [u, 8.25, v], 0.072, 0.038, cream)
  m.pole([u, 8.25, v], [u, 8.33, v], 0.072, 0.014, bronze)
  m.box(u, 0.037, v, mast.w, 0.177, mast.d, gray)
  const mastTop = new T.Group()
  mastTop.rotation.y = Math.PI
  mastTop.position.set(u, 7.36, v)
  g.add(mastTop)
  const fly = pennant(mastTop, [0, 0, 0])
  const stone = surfaces()
  const frame = { x, z, angle: lightPlan.angle }
  const grade = (u, v) => {
    const p = worldAt(frame, u, v)
    return floor(p.x, p.z) - g.position.y
  }
  // Match the ramp to local grade using the same points as the player.
  const fit = (batch, start) => {
    const data = batch.p
    for (let k = start; k < data.length; k += 3)
      data[k + 1] += grade(data[k], data[k + 2])
  }
  const first = m.p.length
  for (let i = 0; i < 8; i++) {
    const b = hall.z + 1.35 * (i - 3.5)
    stone.concrete.box(4.89, -0.059, b, 3.65, 0.2, 1.337, 0xe6ded2)
    m.box(6.83, -0.043, b, 0.22, 0.172, 1.337, 0x996350)
  }
  fit(m, first)
  fit(stone.concrete, 0)
  stone.build(g)
  m.mesh(g)
  return (u, v, t, night = 0) => {
    const range = Math.hypot(u - x, v - z)
    if (range < 350) fly(t)
    update(t, night, range)
  }
}
