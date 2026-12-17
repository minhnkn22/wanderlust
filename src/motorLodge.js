import * as T from 'three'
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js'
import { Batch, plane } from './geometry'
import { lodgePlan } from './lodges'
import { localAt } from './boarding'
import { sign } from './world'
import { milled } from './textiles'
import { coastalPrint, fluting, pottedFern, floorPool } from './rooms'
import { artwork } from './storefront'
import { tint } from './glazing'
import { walker } from './walker'

const brass = 0xbc9159,
  ink = 0x253336,
  wood = 0x734832,
  plaster = 0xffedcf
const left = -Math.PI / 2
const windowPane = new T.MeshStandardMaterial({
  color: 0x80a4ad,
  roughness: 0.15,
  metalness: 0.31,
  transparent: true,
  opacity: 0.26,
  depthWrite: false,
  side: T.DoubleSide,
})
windowPane.onBeforeCompile = tint

// A two-sided sign readable at 55 mph. Only four shared canvas textures.
function blade(group, stone, glow, [paint, accent]) {
  const [x, z, w, d] = lodgePlan.pylon
  stone.box(x, 2.8, z, w, 5.6, d, ink)
  stone.box(x, 4.84, z, 2.56, 3.34, 0.33, brass)
  const face = artwork('lodge-' + paint, 384, 512, (c, W, H) => {
    c.fillStyle = paint
    c.fillRect(0, 0, W, H)
    c.strokeStyle = '#ffebbe'
    c.shadowBlur = 11
    c.shadowColor = '#ffc975'
    c.lineWidth = 4
    c.strokeRect(12, 12, W - 24, H - 24)
    c.textAlign = 'center'
    c.font = 'italic 54px Georgia'
    c.fillStyle = '#ffce76'
    c.fillText('Motor Inn', 192, 106, 332)
    c.font = '900 132px sans-serif'
    c.fillStyle = '#fff2d1'
    c.fillText('MOTEL', 192, 257, 326)
    c.fillStyle = accent
    c.fillRect(28, 311, 328, 135)
    c.fillStyle = '#fff5db'
    c.font = 'bold 59px sans-serif'
    c.fillText('VACANCY', 192, 400, 298)
  })
  for (const k of [-1, 1])
    plane(group, face, x, 4.84, z + 0.17 * k, 2.51, 3.32, k === 1 ? 0 : Math.PI)
  const center = [x - 0.91, 6.55, z]
  for (let j = 0; j < 12; j++) {
    const a = (j * Math.PI) / 6,
      d = j % 3 ? 0.54 : 1.04
    glow.pole(
      center,
      [center[0] + Math.cos(a) * d, center[1] + Math.sin(a) * d, z],
      0.116,
      0.013,
      0xffc46a,
      6,
    )
  }
  glow.pole(
    [x - 0.91, 6.55, z - 0.22],
    [x - 0.91, 6.55, z + 0.22],
    0.265,
    0.265,
    accent,
    14,
  )
}

function fitOut(near, site) {
  const m = new Batch(),
    lights = new Batch()
  const [paint, accent, stone] = site.palette
  const [x, z, w, d] = lodgePlan.counter
  const [u, v, wide, deep] = lodgePlan.mattress
  for (const at of [z, v]) {
    m.box(18.33, 3.012, at, 6.62, 0.039, 4.78, 0xe8d4b2)
    const floor = plane(
      near,
      milled('oak', 2.6, 2.3, 0xbe997c),
      18.33,
      0.057,
      at,
      6.62,
      4.78,
    )
    floor.material.userData.local = true
    floor.rotation.x = -Math.PI / 2
    floor.receiveShadow = true
    for (const k of [-1, 1]) {
      m.box(18.3, 0.146, at + k * 2.375, 6.49, 0.174, 0.047, wood)
      const face = k > 0 ? Math.PI : 0
      m.box(18.1, 1.77, at + k * 2.36, 1.72, 1.15, 0.059, wood)
      coastalPrint(
        near,
        18.1,
        1.77,
        at + k * 2.32,
        1.64,
        1.07,
        k > 0 ? 1 : 2,
        face,
      )
    }
  }
  // Check-in counter, terminal, brass bell and brass room keys.
  m.box(x, 0.58, z, w, 1.06, d, wood)
  fluting(near, x - w * 0.5 - 0.005, 0.61, z, d - 0.055, 0.94, true)
  m.box(x, 1.13, z, w + 0.136, 0.087, d + 0.112, stone)
  lights.box(x - w * 0.5 - 0.021, 1.075, z, 0.019, 0.019, d - 0.092, 0xffcb7d)
  floorPool(near, x - 0.58, 0.062, z, 1.13, 4.3)
  m.box(x, 1.31, z + 0.82, 0.11, 0.29, 0.19, ink)
  m.box(x - 0.01, 1.46, z + 0.82, 0.06, 0.34, 0.49, ink)
  lights.box(x - 0.044, 1.46, z + 0.82, 0.01, 0.25, 0.425, 0x81aba4)
  m.pole(
    [x - 0.27, 1.175, -0.13],
    [x - 0.27, 1.185, -0.13],
    0.082,
    0.082,
    ink,
    16,
  )
  m.pole(
    [x - 0.27, 1.185, -0.13],
    [x - 0.27, 1.239, -0.13],
    0.071,
    0.052,
    brass,
    16,
  )
  m.pole(
    [x - 0.27, 1.239, -0.13],
    [x - 0.27, 1.261, -0.13],
    0.05,
    0.006,
    brass,
    16,
  )
  pottedFern(m, x, 1.17, -1.2, 0.43, 230)
  pottedFern(m, 20, 0.055, -1.98, 1.38, 91)
  m.box(21.44, 1.65, 0, 0.28, 1.68, 3.92, wood)
  for (let j = -5; j <= 5; j++)
    for (let k = 0; k < 3; k++) {
      const y = 1.25 + 0.31 * k
      m.box(21.29, y, j * 0.315, 0.036, 0.26, 0.282, ink)
      m.pole(
        [21.243, y + 0.064, j * 0.315],
        [21.2, y + 0.064, j * 0.315],
        0.02,
        0.017,
        brass,
      )
      if ((j + k) % 3)
        m.box(21.19, y, j * 0.315, 0.026, 0.112, 0.062, j % 2 ? accent : stone)
    }
  sign(near, 'R E C E P T I O N', 21.26, 2.23, 0, 3.45, 0.368, paint, '#ffe6b4')
  for (const k of [-1, 1]) {
    const at = k * 1.1
    m.pole([x, 3.03, at], [x, 2.275, at], 0.012, 0.012, ink)
    lights.pole([x, 2.13, at], [x, 2.36, at], 0.185, 0.057, 0xffd899, 18)
  }
  // Padded headboard, quilt, cotton sheets, reading lights and bedside books.
  function linen(x, y, z, w, h, d, color) {
    const mat = milled('jersey', 1.8, 1.8, color, 0.88)
    mat.userData.local = true
    const part = new T.Mesh(new RoundedBoxGeometry(w, h, d, 2, 0.065), mat)
    part.position.set(x, y, z)
    part.castShadow = part.receiveShadow = true
    near.add(part)
    return part
  }
  m.box(u, 0.275, v, wide - 0.11, 0.38, deep - 0.1, wood)
  m.box(u + 1.3, 0.82, v, 0.18, 1.52, 3.84, paint)
  m.box(u + 1.26, 1.586, v, 0.28, 0.044, 3.92, brass)
  lights.box(u + 1.16, 1.55, v, 0.035, 0.014, 3.8, 0xffd688)
  linen(u, 0.57, v, wide, 0.31, deep, 0xffecd4)
  linen(u - 0.34, 0.748, v, wide - 0.6, 0.18, deep + 0.097, 0xfff4e1)
  linen(u - 0.793, 0.84, v, 0.535, 0.066, deep + 0.077, accent)
  floorPool(near, u, 0.069, v, 3.59, 3.38)
  for (const k of [-1, 1]) {
    linen(
      u + 0.824,
      0.858,
      v + k * 0.451,
      0.52,
      0.208,
      0.84,
      0xfff6eb,
    ).rotation.z = 0.26
    const at = v + k * 1.465
    m.box(u + 0.79, 0.37, at, 0.71, 0.626, 0.676, wood)
    m.box(u + 0.425, 0.459, at, 0.032, 0.283, 0.65, stone)
    m.box(u + 0.397, 0.459, at, 0.023, 0.024, 0.162, brass)
    m.box(u + 0.65, 0.696, at, 0.205, 0.027, 0.132, paint)
    m.pole([u + 0.91, 0.69, at], [u + 0.91, 1.128, at], 0.045, 0.026, brass)
    lights.pole(
      [u + 0.91, 1.048, at],
      [u + 0.91, 1.367, at],
      0.213,
      0.132,
      0xffd699,
      18,
    )
    floorPool(near, u + 0.38, 0.065, at, 1.75, 1.8, true)
  }
  const i = Math.floor(site.s / 100) % 3
  m.box(21.55, 2.102, 5, 0.072, 0.837, 1.239, wood)
  coastalPrint(near, 21.501, 2.102, 5, 1.153, 0.752, i, left)
  m.mesh(near)
  lights.mesh(near, new T.MeshBasicMaterial({ vertexColors: true }), false)
  const clerk = walker(0xffe8d2, paint, false, Math.floor(site.s / 6) % 4)
  clerk.root.position.set(x + 0.956, 0.059, z - 0.097)
  clerk.root.rotation.y = left
  near.add(clerk.root)
  return (time, side) => {
    clerk.root.visible = Math.abs(side) < 13
    if (!clerk.root.visible) return
    clerk.pose(time, 0, 0)
    clerk.root.rotation.y = left - 0.49 * Math.atan2(side, 3)
  }
}

export function motorLodge(parent, a, level, site, width) {
  const g = new T.Group(),
    m = new Batch(),
    lights = new Batch(),
    near = new T.Group()
  const { front, rear, half, opening } = lodgePlan
  g.position.set(a.x, level, a.z)
  g.rotation.y = a.angle
  g.name = site.uid
  parent.add(g)
  const [paint, accent, stone] = site.palette
  const start = width - 0.07
  m.box((22 + start) * 0.5, -0.156, 0, 22 - start, 0.301, 30, 0x595551)
  m.box(17.5, -0.106, 0, 9, 0.31, 26, stone)
  const pavement = plane(
    g,
    milled('stone', 5, 9, 0xccb6a4),
    13.95,
    0.052,
    0,
    1.89,
    25.98,
  )
  pavement.material.userData.local = true
  pavement.rotation.x = -Math.PI / 2
  pavement.receiveShadow = true
  for (let j = -6; j <= 6; j++) {
    m.box(13.95, 0.054, j * 2, 1.89, 0.005, 0.016, 0x776654)
    m.box(13.031, 0.031, j * 2, 0.043, 0.051, 1.967, 0xd0ac7b)
  }
  // A parallel check-in bay fits the highway pull-over controller.
  for (const z of [-3.43, 3.43])
    m.box(8.45, 0.001, z, 3.12, 0.008, 0.089, plaster)
  for (let j = -3; j <= 3; j++)
    m.box(11.67, 0.001, j * 3.55, 2.52, 0.009, 0.073, plaster)
  m.box(rear, 1.544, 0, 0.2, 3.09, half * 2, stone)
  m.box(17.6, 3.168, 0, 9.7, 0.271, 26.7, paint)
  m.box(12.72, 3.206, 0, 0.22, 0.284, 26.83, stone)
  lights.box(12.595, 3.21, 0, 0.031, 0.047, 26.75, 0xffbf7d)
  m.box(14, 3.84, 0, 0.35, 1.11, 7.56, brass)
  sign(g, site.name, 13.814, 3.84, 0, 7.42, 1.013, paint, '#ffe4aa')
  blade(g, m, lights, site.palette)
  for (let j = -half; j <= half; j += 5) {
    m.box((front + rear) * 0.5, 1.54, j, rear - front, 3.08, 0.2, stone)
    m.box(14.79, 1.534, j, 0.42, 3.068, 0.22, wood)
    for (let k = 0; k < 10; k++)
      m.box(14.526, 0.2 + k * 0.286, j, 0.169, 0.255, 0.26, stone)
  }
  const doors = []
  for (let j = -2; j <= 2; j++) {
    const z = j * 5,
      active = z === 0 || z === 5
    m.box(front, 2.768, z, 0.2, 0.555, 5, plaster)
    m.box(front - 0.12, 2.482, z, 0.18, 0.095, 4.86, wood)
    lights.box(13.684, 3.018, z, 0.193, 0.033, 1.45, 0xffdd9d)
    sign(
      g,
      z === 0
        ? 'OFFICE'
        : 'ROOM ' + (z === 5 ? '01' : j === 2 ? '02' : j === -1 ? '03' : '04'),
      14.84,
      2.775,
      z,
      1.72,
      0.29,
      paint,
      '#ffe4aa',
    )
    for (const k of [-1, 1]) {
      const side = z + k * (opening + 2.4) * 0.5,
        w = 2.4 - opening
      m.box(front, 0.463, side, 0.18, 0.86, w, paint)
      m.box(front - 0.074, 0.9, side, 0.275, 0.06, w, wood)
      m.box(front, 1.23, z + k * (opening + 0.047), 0.186, 2.493, 0.091, ink)
      if (active)
        plane(g, windowPane, front, 1.665, side, w - 0.056, 1.52, left)
      else {
        for (let f = 0; f < 14; f++)
          m.box(
            front + 0.06 * (f % 2),
            1.66,
            side + (f - 6.5) * 0.092,
            0.12,
            1.56,
            0.093,
            f % 2 ? stone : 0xd6b28d,
          )
      }
      m.box(front, 1.98, side, 0.099, 0.042, w, ink)
    }
    // Meeting stiles part into the two side lights. The leaves stay
    // rendered throughout the motion, even when viewed from the room.
    for (const side of [-1, 1]) {
      const leaf = new T.Group(),
        b = new Batch()
      const trim = z === 0 ? paint : accent
      b.box(0, 1.255, 0, 0.074, 2.416, opening - 0.011, trim)
      b.box(-0.042, 0.342, 0, 0.017, 0.434, opening - 0.15, paint)
      b.box(-0.042, 1.493, 0, 0.017, 1.704, opening - 0.15, paint)
      for (let j = -3; j <= 3; j++)
        b.box(-0.052, 1.493, j * 0.116, 0.019, 1.668, 0.019, trim)
      b.box(-0.063, 0.61, 0, 0.047, 0.036, opening - 0.148, brass)
      b.box(-0.064, 1.121, -side * 0.371, 0.035, 0.312, 0.074, ink)
      b.box(-0.123, 1.122, -side * 0.371, 0.068, 0.236, 0.037, brass)
      b.mesh(leaf)
      leaf.position.set(front + 0.17, 0, z + side * opening * 0.5)
      g.add(leaf)
      if (active) doors.push({ leaf, z, side })
    }
  }
  for (const z of [-11.56, -6.89, 11.75])
    pottedFern(m, 14.22, 0.067, z, 1.05, z * 43)
  m.mesh(g)
  lights.mesh(g, new T.MeshBasicMaterial({ vertexColors: true }), false)
  let animate
  g.add(near)
  g.userData.station = true
  g.userData.animate = (time, d, p, dt) => {
    if (d > 61) {
      near.visible = false
      return
    }
    if (!animate) animate = fitOut(near, site)
    near.visible = true
    const [u, v] = localAt(a, p)
    animate(time, v)
    for (const { leaf, z, side } of doors) {
      const open =
        u > front - 0.66 && Math.abs(v - z) < 2.44
          ? 1
          : 1 - T.MathUtils.smoothstep(Math.hypot(u - front, v - z), 1.1, 3.67)
      leaf.position.z = T.MathUtils.damp(
        leaf.position.z,
        z + side * opening * (0.5 + open),
        10.6,
        dt,
      )
    }
  }
}
