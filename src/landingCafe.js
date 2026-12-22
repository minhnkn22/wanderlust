import region from './builder/malibu.json'
import { longboard } from './shoreGear'
import { dressLocal } from './regulars'
import { plan } from './rituals'
import { dolphins } from './pod'
import * as T from 'three'
import { Batch, paint, plane, rand } from './geometry'
import { nighttime, buildings } from './environment'
import { panes } from './glazing'
import { placeProps } from './coastProps'
import { walker } from './walker'
import { drawProduct } from './stock'
import { tables, benches, cafe } from './terrace'

const cream = 0xfff3d9,
  green = 0x124941,
  ink = 0x162e34,
  brass = 0xcc9051,
  wood = 0x985532,
  tomato = 0xc84228
// Paint the shop lettering once, reuse it across tile unloads.
const labels = new Map()
function label(group, key, x, y, z, w, h, yaw = 0) {
  if (!labels.has(key)) {
    const map = paint(1024, Math.round((1024 * h) / w), (c, W, H) => {
      const color = key === 'TIDE & TACKLE' ? '#96341f' : '#113b39'
      c.fillStyle = color
      c.fillRect(0, 0, W, H)
      c.strokeStyle = '#ddaf67'
      c.lineWidth = 4
      c.strokeRect(12, 12, W - 24, H - 24)
      c.fillStyle = '#fff3d8'
      c.textAlign = 'center'
      if (key === 'menu') {
        c.font = 'italic bold 110px Georgia'
        c.fillText('Daybreak', 512, 161)
        c.font = 'bold 39px sans-serif'
        c.fillStyle = '#e8bf81'
        c.fillText('C O F F E E    /    M A L I B U', 512, 238)
        ;['Cold brew', 'Fish sandwich', 'Spring water'].forEach((name, i) => {
          c.textAlign = 'left'
          c.font = 'bold 63px Georgia'
          c.fillStyle = '#fff5db'
          c.fillText(name, 80, 391 + i * 142)
          c.textAlign = 'right'
          c.fillText(['3.50', '8.75', '1.75'][i], 930, 391 + i * 142)
          c.fillStyle = color
          c.strokeRect(80, 435 + i * 142, 850, 1)
        })
        c.fillStyle = '#ecbf7a'
        c.font = 'italic 47px Georgia'
        c.textAlign = 'center'
        c.fillText('See you at sunset', 512, 861)
      } else {
        c.font = 'bold ' + Math.round(H * 0.56) + 'px Georgia'
        c.fillText(key, 512, H * 0.685, 908)
      }
    })
    labels.set(key, new T.MeshBasicMaterial({ map }))
  }
  plane(group, labels.get(key), x, y, z, w, h, yaw)
}
function canopy(m, x, y, z, w, d, color) {
  const n = Math.round(w / 0.29)
  for (let i = 0; i < n; i++) {
    const a = x - w / 2 + (w * i) / n,
      b = a + w / n,
      k = i % 2 ? cream : color
    m.quad([a, y, z], [b, y, z], [b, y - 0.51, z + d], [a, y - 0.51, z + d], k)
    const point = (t) => [
      a + t * (b - a),
      y - 0.64 - 0.058 * Math.sin(t * Math.PI),
      z + d,
    ]
    for (let j = 0; j < 4; j++)
      m.quad(
        [a + (j * (b - a)) / 4, y - 0.51, z + d],
        [a + ((j + 1) * (b - a)) / 4, y - 0.51, z + d],
        point((j + 1) / 4),
        point(j / 4),
        k,
      )
  }
  for (const s of [-1, 1]) {
    const u = x + s * (w / 2 - 0.12)
    m.pole([u, y - 1.18, z], [u, y - 0.54, z + d], 0.022, 0.022, brass)
  }
}
function greenery(m, x, y, z, seed) {
  const r = rand(seed)
  m.pole([x, y, z], [x, y + 0.58, z], 0.24, 0.35, 0xb36042, 18)
  m.pole([x, y + 0.49, z], [x, y + 0.61, z], 0.368, 0.368, 0xc17853, 18)
  m.pole([x, y + 0.61, z], [x, y + 0.62, z], 0.34, 0.34, 0x392720, 18)
  for (let i = 0; i < 58; i++) {
    const a = i * 2.4,
      rad = 0.13 + 0.51 * r(),
      height = 0.49 + r() * 0.7 - 0.75 * rad
    const leaf = (t, b) => {
      const d = 0.07 + rad * t * t,
        f = Math.sin(Math.PI * t) * b * 0.075
      return [
        x + d * Math.cos(a) - f * Math.sin(a),
        y + 0.56 + height * t - 0.24 * t ** 5 - Math.abs(f) * 0.47,
        z + d * Math.sin(a) + f * Math.cos(a),
      ]
    }
    for (let j = 0; j < 4; j++)
      for (const k of [-1, 1])
        m.quad(
          leaf(j / 4, 0),
          leaf(j / 4, k),
          leaf((j + 1) / 4, k),
          leaf((j + 1) / 4, 0),
          [0x3a653a, 0x72894a, 0x2e5436, 0x8c9947][(i + (k > 0 ? 1 : 0)) % 4],
        )
    if (i % 6 === 0)
      m.pole(
        leaf(0.62, 0),
        leaf(0.95, 0),
        0.025,
        0.059,
        i % 12 ? 0xfc8127 : 0xe7544d,
      )
  }
}
function counter(dock) {
  const room = new T.Group(),
    m = new Batch(),
    lights = new Batch()
  room.position.set(cafe.x, 0, cafe.z)
  room.rotation.y = Math.PI / 2
  dock.add(room)
  // Recessed service bay, grooved millwork, tiled backsplash, oak shelves.
  m.box(0, 1.55, -2.75, 6.1, 3.1, 0.16, green)
  for (let i = 0; i < 15; i++)
    m.box(0, 0.1 + i * 0.2, -2.64, 6, 0.185, 0.02, i % 3 ? 0x367469 : 0x316960)
  for (let i = 0; i < 22; i++)
    m.box(-3 + i * 0.28, 1.42, -2.62, 0.011, 2.8, 0.01, 0x234844)
  for (const s of [-1, 1]) {
    m.box(3 * s, 1.52, -1.4, 0.16, 3.1, 2.9, wood)
    m.box(s * 2.96, 1.53, 0.04, 0.19, 3, 0.17, green)
    for (const h of [1.38, 1.97]) {
      m.box(s * 1.84, h, -2.46, 1.92, 0.065, 0.4, wood)
      for (let i = 0; i < 8; i++) {
        const x = s * (1.09 + 0.216 * i)
        if (h > 1.5) drawProduct(m, 'coffee', x, h + 0.04, -2.43)
        else
          m.pole(
            [x, h + 0.03, -2.47],
            [x, h + 0.34, -2.47],
            0.088,
            0.098,
            [0xb34623, cream, brass, ink][i % 4],
            12,
          )
      }
    }
    for (const x of [1.17, 2.42]) {
      if (s < 0 && x < 2) continue
      m.pole([x * s, 3, -0.73], [x * s, 2.26, -0.73], 0.014, 0.014, ink)
      m.pole(
        [x * s, 2.24, -0.73],
        [x * s, 2.48, -0.73],
        0.245,
        0.065,
        brass,
        20,
      )
      lights.pole(
        [x * s, 2.19, -0.73],
        [x * s, 2.24, -0.73],
        0.134,
        0.211,
        cream,
        16,
      )
    }
  }
  m.box(0, 2.98, -1.32, 6, 0.1, 2.82, wood)
  m.box(0, 0.49, -0.08, 6, 0.98, 0.66, green)
  for (let j = 0; j < 53; j++)
    m.box(
      -2.86 + j * 0.11,
      0.52,
      0.265,
      0.088,
      0.84,
      0.04,
      j % 3 ? 0x216353 : 0x215849,
    )
  m.box(0, 0.99, -0.06, 6.2, 0.105, 0.88, 0xc3834b)
  m.box(0, 0.89, 0.29, 6.1, 0.035, 0.04, brass)
  label(room, 'DAYBREAK', 0, 0.54, 0.296, 2.32, 0.51)
  label(room, 'menu', -1.735, 1.996, -1.54, 1.59, 1.49)
  m.box(-1.735, 1.996, -1.573, 1.64, 1.53, 0.054, brass)
  for (const a of [-2.39, -1.12])
    m.pole([a, 2.72, -1.568], [a, 2.97, -1.568], 0.016, 0.016, ink)
  m.box(0, 3.62, 0, 6.12, 1.39, 0.16, cream)
  label(room, 'DAYBREAK  COFFEE', 0, 3.64, 0.1, 4.78, 0.62)
  canopy(m, 0, 3.28, 0.09, 6.65, 1.43, green)
  // Glass pastry case with two rows of scanned pastries
  const buns = []
  for (const y of [1.09, 1.325, 1.58]) {
    m.box(-1.85, y, -0.04, 1.48, 0.04, 0.62, ink)
    lights.box(-1.85, y - 0.028, 0.19, 1.39, 0.018, 0.03, 0xffd19e)
    if (y < 1.5)
      for (let i = 0; i < 6; i++)
        buns.push([-2.45 + i * 0.24, y + 0.021, 0.075, i * 0.7])
  }
  placeProps(room, 'cafe-pastry', buns)
  for (const x of [-2.57, -1.13]) m.box(x, 1.34, 0.25, 0.045, 0.51, 0.05, brass)
  const windowMat = new T.MeshStandardMaterial({
    color: 0xbce1ea,
    transparent: true,
    opacity: 0.135,
    roughness: 0.17,
    depthWrite: false,
  })
  windowMat.userData.local = true
  plane(room, windowMat, -1.85, 1.34, 0.258, 1.46, 0.49)
  m.box(1.91, 1.26, -0.05, 1.04, 0.44, 0.55, 0xb33925)
  for (const h of [1.1, 1.44]) m.box(1.91, h, -0.05, 1.07, 0.042, 0.58, brass)
  for (let i = 0; i < 6; i++) {
    const x = 1.51 + i * 0.16
    m.pole([x, 1.46, 0], [x, 1.58, 0], 0.056, 0.069, cream, 12)
    drawProduct(m, 'coffee', -1 + i * 0.116, 1.046, -0.04)
  }
  m.box(0.92, 1.18, 0.16, 0.29, 0.26, 0.06, ink)
  m.box(0.92, 1.19, 0.195, 0.24, 0.18, 0.016, 0x508089)
  m.mesh(room, buildings)
  lights.mesh(room, new T.MeshBasicMaterial({ vertexColors: true }), false)
  const actor = walker(0xffeccf, green, false, 2)
  room.add(actor.root)
  const cup = new Batch()
  drawProduct(cup, 'coffee', 0, 0, 0)
  const order = cup.mesh(room)
  return (t, x, z, action) => {
    const making = action?.kind === 'pay' && action.outlet === 'Daybreak'
    const progress = making ? action.pct : 0
    const reach = T.MathUtils.smoothstep(progress, 0.45, 0.94)
    actor.root.position.set(
      0.09 + 0.52 * Math.sin(progress * Math.PI),
      0.02,
      -0.73 + reach * 0.2,
    )
    actor.root.rotation.y = making
      ? 0.64 * Math.sin(progress * 6.28)
      : T.MathUtils.clamp(Math.atan2(196 - z, x + 4), -0.82, 0.82) * 0.68
    actor.pose(t, 0, 0)
    actor.bones.Head.rotation.y *= 0.35
    order.visible = making && action.prop === 'coffee'
    order.position.set(
      0.67 * (1 - reach),
      1.05 + 0.12 * Math.sin(Math.PI * reach),
      -0.19 + 0.35 * reach,
    )
    if (order.visible) {
      actor.bones.Spine.rotation.x += 0.23 * reach
      actor.bones.Head.rotation.x += 0.21
      const center = order.position.clone().sub(actor.root.position)
      center.y += 0.099
      center.applyQuaternion(actor.root.quaternion.clone().invert())
      actor.grip(
        center,
        'Right',
        T.MathUtils.smoothstep(progress, 0.18, 0.51) *
          (1 - T.MathUtils.smoothstep(progress, 0.9, 1)),
        'cup',
      )
    }
  }
}

function terraceTable(m, x, z, side) {
  const shade = side < 0 ? 0xd65332 : 0x187a79
  const leg = (x, z, y, h, r, s, c, n = 12) =>
    m.pole([x, y, z], [x, y + h, z], r, s, c, n)
  leg(x, z, 0.01, 0.11, 0.362, 0.29, ink)
  leg(x, z, 0.09, 0.67, 0.06, 0.056, wood)
  // Offset cantilever preserves the view across the table.
  const arm = x + side * 0.63
  m.pole([x, 0.58, z], [arm, 0.66, z], 0.04, 0.04, brass)
  leg(arm, z, 0.66, 1.65, 0.037, 0.032, wood)
  m.pole([arm, 2.31, z], [x, 2.78, z], 0.032, 0.032, wood)
  leg(x, z, 2.7, 0.2, 0.041, 0.03, brass)
  leg(x, z, 0.723, 0.071, 0.695, 0.695, wood, 32)
  leg(x, z, 0.792, 0.012, 0.689, 0.689, cream, 32)
  leg(x, z, 0.804, 0.001, 0.689, 0, cream, 32)
  for (const r of [0.645, 0.658])
    leg(x, z, 0.805, 0.0002, r, r - 0.005, green, 64)
  leg(x, z, 2.88, 0.115, 0.06, 0.037, brass)
  const point = (i, t) => [
    x + Math.cos((i * Math.PI) / 8) * 1.74 * t,
    2.89 - 0.37 * t - 0.119 * t * t,
    z + Math.sin((i * Math.PI) / 8) * 1.74 * t,
  ]
  for (let i = 0; i < 16; i++) {
    const col = i % 2 ? cream : shade
    m.tri(point(i, 0), point(i, 0.48), point(i + 1, 0.48), col)
    m.quad(
      point(i, 0.48),
      point(i, 1),
      point(i + 1, 1),
      point(i + 1, 0.48),
      col,
    )
    const skirt = (j) => {
      const p = point(j, 1)
      p[1] -= 0.114
      return p
    }
    m.quad(point(i, 1), point(i + 1, 1), skirt(i + 1), skirt(i), col)
    m.pole([x, 2.72, z], point(i, 1), 0.018, 0.013, wood, 5)
  }
  for (const s of [-1, 1]) {
    const a = z + s * 1.12
    for (const b of [-1, 1]) {
      for (const d of [-1, 1])
        m.pole(
          [x + b * 0.25, 0.01, a + d * 0.217],
          [x + b * 0.219, 0.437, a + d * 0.185],
          0.026,
          0.021,
          green,
        )
      m.pole(
        [x + b * 0.212, 0.42, a + s * 0.19],
        [x + b * 0.237, 0.888, a + s * 0.32],
        0.025,
        0.022,
        green,
      )
    }
    for (let i = -2; i <= 2; i++) {
      m.box(x, 0.411, a + i * 0.098, 0.523, 0.038, 0.089, wood)
      m.box(
        x,
        0.743 + i * 0.062,
        a + s * (0.283 + i * 0.017),
        0.509,
        0.048,
        0.039,
        wood,
      )
    }
  }
  leg(x + 0.3, z, 0.804, 0.163, 0.058, 0.034, 0xe8a46c)
  for (let i = 0; i < 6; i++)
    m.pole(
      [x + 0.3, 0.95, z],
      [
        x + 0.3 + 0.08 * Math.cos(i),
        1.13 + 0.06 * Math.sin(i * 3),
        z + 0.08 * Math.sin(i),
      ],
      0.003,
      0.022,
      i % 2 ? tomato : cream,
    )
}
const bulbTexture = paint(96, 96, (c) => {
  const g = c.createRadialGradient(48, 48, 0, 48, 48, 48)
  for (const [stop, a] of [
    [0, 1],
    [0.09, 0.75],
    [0.24, 0.17],
    [0.64, 0.038],
    [1, 0],
  ])
    g.addColorStop(stop, 'rgba(255,175,84,' + a + ')')
  c.fillStyle = g
  c.fillRect(0, 0, 96, 96)
})
export function* landingCafe(dock) {
  const base = new T.Group()
  dock.add(base)
  const m = new Batch(),
    bulbs = new Batch(),
    glass = new Batch(),
    stars = []
  function bulb(x, y, z) {
    m.pole([x, y, z], [x, y - 0.096, z], 0.025, 0.035, ink)
    bulbs.pole([x, y - 0.088, z], [x, y - 0.159, z], 0.041, 0.052, cream, 8)
    bulbs.pole([x, y - 0.159, z], [x, y - 0.19, z], 0.052, 0.017, cream, 8)
    stars.push(x, y - 0.137, z)
  }
  for (const side of [-1, 1]) {
    yield
    const accent = side < 0 ? 0x243d4b : 0x253b59
    for (const end of [-1, 1]) {
      const wall = new T.Group()
      wall.position.set(side * 9, 0, 196 + 8.5 * end)
      wall.rotation.y = end < 0 ? Math.PI : 0
      base.add(wall)
      const trim = new Batch()
      const shop = side < 0 ? 'DAYBREAK' : 'TIDE & TACKLE'
      label(wall, shop, 0, 4.23, 0.19, 5.66, 0.877)
      trim.box(0, 4.23, 0.099, 5.74, 0.934, 0.14, cream)
      canopy(trim, 0, 3.59, 0.15, 8.55, 1.74, accent)
      trim.box(0, 0.34, 0.095, 9.95, 0.664, 0.18, accent)
      trim.box(0, 0.68, 0.186, 9.97, 0.078, 0.26, cream)
      for (const k of [-1, 1]) {
        trim.box(k * 4.85, 1.99, 0.105, 0.3, 4.11, 0.23, cream)
        trim.box(k * 4.2, 1.58, 0.22, 0.104, 3.2, 0.13, accent)
        trim.pole(
          [k * 4.19, 2.27, 0.15],
          [k * 4.19, 3.02, 1.74],
          0.036,
          0.036,
          accent,
        )
      }
      trim.mesh(wall, buildings)
      for (const k of [-1, 1])
        greenery(
          m,
          side * 9 + k * 4.25,
          0,
          196 + 9.12 * end,
          55 + side * 8 + k + end * 49,
        )
    }
    // Copper-edged boxes of trailing foliage along both shop fronts.
    const r = rand(78 + side)
    for (const end of [-1, 1]) {
      const z = 196 + end * 8.93,
        x = side * 9
      m.box(x, 0.595, z, 5.02, 0.32, 0.46, wood)
      for (const h of [0.51, 0.73]) m.box(x, h, z, 5.08, 0.037, 0.5, brass)
      for (let i = 0; i < 110; i++) {
        const a = x + r() * 4.87 - 2.42
        const b = z + end * (r() * 0.38 - 0.12)
        const y = 0.864 + r() * 0.28
        m.pole(
          [a, 0.72, b],
          [a + 0.16 * r() - 0.08, y, b + 0.14 * end],
          0.086,
          0.022,
          [0x385635, 0x567239, 0x749050][i % 3],
          5,
        )
        if (i % 3 === 0)
          m.pole(
            [a, y - 0.12, b + 0.11 * end],
            [a, y + 0.038, b + 0.118 * end],
            0.022,
            0.083,
            i % 4 ? 0xf65641 : cream,
            6,
          )
      }
    }
    // Window surrounds and shiplap beside the recessed service bays.
    const edge = side * 4
    for (const [middle, length] of side > 0
      ? [[196, 17]]
      : [
          [190.25, 5.5],
          [201.75, 5.5],
        ]) {
      for (let j = 0; j < 16; j++)
        m.box(
          edge - side * 0.076,
          0.124 + j * 0.25,
          middle,
          0.031,
          0.024,
          length,
          0xd1c9b7,
        )
      m.box(edge - side * 0.081, 0.34, middle, 0.135, 0.67, length, accent)
      m.box(edge - side * 0.15, 0.723, middle, 0.28, 0.087, length, cream)
    }
    for (let j = -4; j <= 4; j++) {
      if (side < 0 && Math.abs(j) < 2) continue
      const z = 196 + j * 1.73
      glass.box(edge - side * 0.105, 1.882, z, 0.078, 2.18, 1.52, cream)
      for (const t of [-1, 0, 1]) {
        m.box(
          edge - side * 0.16,
          1.882,
          z + t * 0.771,
          0.123,
          2.28,
          0.07,
          cream,
        )
        m.box(
          edge - side * 0.16,
          1.882 + t * 1.094,
          z,
          0.125,
          0.081,
          1.62,
          cream,
        )
      }
    }
    for (let j = -5; j <= 5; j++)
      if (side > 0 || Math.abs(j) > 1)
        m.box(side * 4, 3.82, 196 + j * 1.57, 1.25, 0.16, 0.14, wood)
    // Side posts for the last two spans out over the dining deck.
    for (const z of [181, 207, 220]) {
      m.pole([side * 13.85, 0, z], [side * 13.85, 4.6, z], 0.102, 0.067, green)
      m.pole(
        [side * 13.85, 4.58, z],
        [side * 13.85, 4.72, z],
        0.129,
        0.075,
        brass,
      )
    }
  }
  for (const z of [181, 189, 196, 203, 207, 220]) {
    const small = z > 185 && z < 206,
      w = small ? 4 : 13.85,
      n = small ? 10 : 30
    const pt = (i) => [
      -w + (2 * w * i) / n,
      (small ? 3.91 : 4.56) -
        (small ? 0.59 : 1.46) * Math.sin((i * Math.PI) / n),
      z,
    ]
    for (let i = 0; i < n; i++) {
      m.pole(pt(i), pt(i + 1), 0.014, 0.014, ink, 4)
      bulb(...pt(i + 0.5))
    }
  }
  for (const a of tables) terraceTable(m, a.x, a.z, a.side)
  const seats = benches.flatMap(({ x, z }) =>
    [-0.61, 0.61].map((d) => [x, 0, z + d, -Math.PI / 2]),
  )
  placeProps(base, 'pier-seat', seats).castShadow = true
  const shop = region.outfitter
  yield
  const stand = new T.Group()
  stand.position.set(shop.x, 0, shop.z)
  stand.rotation.y = -Math.PI / 2
  base.add(stand)
  const rack = new Batch()
  rack.box(0, 1.47, 0.08, 5, 2.94, 0.18, ink)
  rack.box(0, 0.52, 0.28, 5, 1, 0.39, wood)
  for (let i = -14; i <= 14; i++)
    rack.box(i * 0.169, 0.51, 0.481, 0.152, 0.98, 0.036, tomato)
  rack.box(0, 1.04, 0.28, 5.14, 0.079, 0.53, cream)
  for (const y of [1.16, 1.61, 2.06]) {
    rack.box(0.23, y, 0.32, 2.89, 0.04, 0.29, wood)
    for (let i = 0; i < 11; i++) {
      const u = i * 0.25 - 1.05
      rack.box(u, y + 0.19, 0.27, 0.213, 0.298, 0.052, cream)
      rack.box(
        u,
        y + 0.29,
        0.304,
        0.214,
        0.086,
        0.018,
        [green, tomato, brass][i % 3],
      )
      rack.pole(
        [u - 0.041, y + 0.08, 0.31],
        [u + 0.041, y + 0.209, 0.31],
        0.011,
        0.027,
        i % 2 ? ink : brass,
      )
    }
  }
  for (const side of [-1, 1]) {
    const board = longboard(stand)
    board.position.set(side * 1.926, 1.38, 0.39)
    board.rotation.set(-Math.PI / 2, side * 0.09, 0)
  }
  canopy(rack, 0, 3.34, 0.08, 5.23, 1.26, tomato)
  rack.mesh(stand, buildings)
  label(stand, shop.name.toUpperCase(), 0, 2.72, 0.23, 3.39, 0.48)
  label(stand, 'SURF   /   FISH   /   SUPPLY', 0, 0.6, 0.51, 2.57, 0.31)
  yield
  const serve = counter(base)
  yield
  const swim = dolphins(dock)
  const guest = walker(0xeaffd8, null, true, 3)
  guest.bones.Head.getObjectByName('Driver').userData.cut(1)
  dressLocal(guest, 3, 0x3b485a, 0xc46a47, true)
  guest.root.position.set(7.45, 0.02, 207.88)
  guest.root.rotation.y = -0.14
  base.add(guest.root)
  const sip = plan('coffee', { sips: 2 })
  m.mesh(base, buildings)
  glass.mesh(base, panes, false)
  const hot = new T.MeshBasicMaterial({ vertexColors: true })
  bulbs.mesh(base, hot, false)
  // A single additive batch, avoiding hundreds of individual sprites or lights.
  const glow = new T.PointsMaterial({
    map: bulbTexture,
    transparent: true,
    depthWrite: false,
    blending: T.AdditiveBlending,
    size: 1.22,
  })
  glow.userData.local = true
  const points = new T.BufferGeometry()
  points.setAttribute('position', new T.Float32BufferAttribute(stars, 3))
  base.add(new T.Points(points, glow))
  return (time, u, v, action, lamp) => {
    base.visible = v > 14
    swim(v > 100 ? time : 24)
    if (!base.visible) return
    serve(time, u, v, action)
    const pct = (time % 15) / 2.9
    guest.root.visible = v > 149
    if (guest.root.visible) {
      guest.pose(
        time,
        0,
        0,
        0,
        pct < 1 ? { kind: 'coffee', prop: 'coffee', pct, ...sip } : null,
        'coffee',
        false,
        0,
        1,
        0,
        0,
        null,
        0,
        0,
        null,
        0,
        {},
        null,
        0.43,
      )
      guest.bones.Head.rotation.y += 0.39 * Math.sin(time * 0.34)
    }
    const night = nighttime.value
    glow.opacity = 0.09 + night * 0.79
    hot.color.setScalar(1.19 + night * 3)
    if (v > 172 && lamp) {
      lamp.position.set(-2.53, 2.36, 196).applyMatrix4(dock.matrix)
      lamp.intensity = (6 + night * 25) * T.MathUtils.smoothstep(v, 172, 188)
    }
  }
}

// Scattered light on the planks from each suspended festoon. Use deck-local
// coordinates so the pools stay anchored as the player turns and moves.
let timber
export function pierTimber(scan) {
  if (timber) return timber
  timber = scan.clone()
  timber.onBeforeCompile = (s) => {
    s.uniforms.afterHours = nighttime
    s.vertexShader =
      'varying vec2 plank;\n' +
      s.vertexShader.replace(
        '#include <begin_vertex>',
        '#include <begin_vertex>\nplank=position.xz;',
      )
    s.fragmentShader =
      'varying vec2 plank;uniform float afterHours;\n' +
      s.fragmentShader.replace(
        '#include <opaque_fragment>',
        `
  vec2 uvPier=vec2(abs(plank.x),plank.y);
  float lines=abs(mod(uvPier.y-178.,7.)-3.5);
  float court=1.-smoothstep(3.,6.,uvPier.x);
  float table=length(uvPier-vec2(7.45,213.+(uvPier.y<213.?-4.:3.8)));
  float occlusion=mix(.31,1.,smoothstep(.0,1.58,table));
  float front=length(vec2(max(0.,abs(uvPier.x-9.)-5.),max(0.,abs(uvPier.y-196.)-8.5)));
  occlusion*=.39+.61*smoothstep(0.,1.,front);
  // Plank ends land on joists. Keep the iron fasteners and lateral
  // seams fixed to the deck and fade subpixel detail on the horizon.
  float row=floor(uvPier.y/.244);
  float shift=mod(row,3.)*1.795;
  float seam=abs(mod(plank.x+shift+2.6925,5.385)-2.6925);
  float pixel=max(fwidth(plank.x),fwidth(plank.y));
  float detail=1.-smoothstep(.009,.042,pixel);
  float bolt=length(vec2(abs(mod(plank.x+.44875,.8975)-.44875)-.033,abs(fract(vMapUv.x*5.)-.5)*.244-.068));
  float pin=(1.-smoothstep(.009,.017+pixel*.45,bolt))*detail;
  occlusion*=1.-(1.-smoothstep(.003,.012+pixel*.22,seam))*.61*detail;
  occlusion*=1.-.62*pin;
  vec2 railDelta=vec2(uvPier.x-5.,abs(mod(uvPier.y-16.,20.)-10.));
  float span=smoothstep(21.95,22.02,uvPier.y)*(1.-smoothstep(179.96,180.03,uvPier.y));
  float seatDist=length(vec2(railDelta.x,max(0.,railDelta.y-1.13)));
  occlusion*=1.-span*(.55*exp(-5.6*seatDist*seatDist)+.15*smoothstep(4.98,5.55,uvPier.x));
  vec2 porch=max(vec2(0.),abs(uvPier-vec2(9.,8.))-vec2(4.5,7.));
  occlusion*=.41+.59*smoothstep(0.,1.47,length(porch));
  // Pale salt wear along the edges of the timber.
  outgoingLight*=occlusion*vec3(1.17,1.09,1.);
  float lamp=length(vec2(uvPier.x-5.28,mod(uvPier.y-17.,10.)-5.));
  outgoingLight+=diffuseColor.rgb*afterHours*vec3(1.,.63,.33)*
    (span*1.91*exp(-lamp*lamp*.86)+1.4*exp(-dot(porch,porch)*.18)+.71*exp(-pow(abs(uvPier.y+2.3),2.)*.27))*occlusion;
  float amber=exp(-.124*lines*lines)*court+.62*exp(-.19*front*front);
  amber+=.65*exp(-table*table*.34)+.4*exp(-.062*pow(abs(uvPier.y-219.),2.));
  outgoingLight+=smoothstep(176.,182.,uvPier.y)*afterHours*diffuseColor.rgb*vec3(1.,.47,.18)*amber*occlusion*1.62;
  #include <opaque_fragment>`,
      )
  }
  return timber
}
